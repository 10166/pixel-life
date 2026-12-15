import Foundation
import WorldCore
import PixelArt

@MainActor
extension Host {
    private func writeFailed(_ detail: String) {
        saveProblem = "没有写入存档。\(detail)"
        // Retry a transient disk failure sooner than the normal minute.
        lastSave = now-45
    }

    /// A result from a prior asynchronous write must not dismiss a newer error
    /// or leave a warning on another save slot after switching rivers.
    @discardableResult
    func save(_ file: GameFile, sync: Bool, slot: SaveStore.Slot = .current,
              beforeCrisis: GameFile? = nil) -> Bool {
        guard storeHealthy else { return false }
        let disk = store
        writeSequence += 1
        let ticket = writeSequence
        lastSave = now
        if sync || beforeCrisis != nil {
            do {
                try writer.sync { try disk.write(file,as:slot,beforeCrisis:beforeCrisis) }
                if !saveProblem.isEmpty && slot == .current { saveProblem = "" }
                savedThrough = max(savedThrough,file.savedAt)
                return true
            } catch {
                writeFailed(error.localizedDescription)
                return false
            }
        }
        savedThrough = max(savedThrough,file.savedAt)
        writer.async { [weak self] in
            let failure: String?
            do { try disk.write(file,as:slot); failure = nil }
            catch { failure = error.localizedDescription }
            DispatchQueue.main.async {
                guard let self,self.writeSequence == ticket else { return }
                if let failure { self.writeFailed(failure) }
                else if !self.saveProblem.isEmpty && slot == .current { self.saveProblem = "" }
            }
        }
        return true
    }

    @discardableResult
    func persist(sync: Bool = false, slot: SaveStore.Slot = .current) -> Bool {
        save(archive(),sync:sync,slot:slot)
    }

    /// Record offline settlement before displaying it. On an unavailable disk
    /// resolve an already accepted impact, but do not grant any extra days.
    func settleAbsence(_ file: inout GameFile, at date: Date) -> Int {
        var next = file
        let count = next.resume(at:date)
        if next.world.era != file.world.era || next.world.epoch != file.world.epoch {
            next.timetable.trainSeconds = 0
        }
        if count > 0 || file.pendingImpact != nil {
            guard save(next,sync:true) else {
                _ = file.resume(at:file.savedAt)
                return 0
            }
        }
        file = next
        return count
    }

    /// Keep the exact simulation state and fractional time until both the
    /// pre-crisis checkpoint and its outcome (or the new epoch) are durable.
    func advanceCivilization(_ elapsed: Double) -> Int {
        let budget = 240
        let risks: CrisisRate? = pendingImpact == nil && storeHealthy ? prefs.crises : nil
        let rebirth = world.disaster.map { $0.age+budget >= Disaster.recovery } ?? false
        let warning = world.threat?.sheltered == false && risks != nil && (risks != .peaceful || world.threat?.induced == true)
        guard rebirth || warning else {
            return driver.advance(&world,elapsed:elapsed,pace:prefs.pace,weather:weatherOverride,
                                  budget:budget,momentary:momentary,crises:risks)
        }
        guard now >= retryRebirthAt else { return 0 }
        var next = world
        var clock = driver
        let steps = clock.advance(&next,elapsed:elapsed,pace:prefs.pace,weather:weatherOverride,
                                  budget:budget,momentary:momentary,crises:risks)
        if let atRisk = clock.beforeCrisis {
            var checkpoint = archive()
            checkpoint.world = atRisk
            var result = checkpoint
            result.world = next
            if next.era != atRisk.era || next.disaster != nil { result.timetable.trainSeconds = 0 }
            guard save(result,sync:true,beforeCrisis:checkpoint) else {
                retryRebirthAt = now+8
                return 0
            }
            retryRebirthAt = 0
        }
        if next.epoch != world.epoch {
            var first = archive()
            first.world = next
            first.timetable.trainSeconds = 0
            guard save(first,sync:true) else {
                retryRebirthAt = now+8
                return 0
            }
            retryRebirthAt = 0
        }
        world = next
        driver = clock
        return steps
    }

    @discardableResult
    func rollback(_ slot: SaveStore.Slot = .beforeImpact) -> Bool {
        guard storeHealthy, pendingImpact == nil else { return false }
        let disk = store, live = archive()
        do {
            let file = try writer.sync { try disk.rollback(from:live,slot:slot) }
            writeSequence += 1
            lastSave = now
            lastFrame = now
            savedThrough = file.savedAt
            saveProblem = ""
            disarm()
            clearFlight(settle:false)
            endTour()
            subject = nil
            followTrain = false
            world = file.world
            relayScreen.reset(at:world.listening?.elapsed ?? 0)
            audio.stopEffects()
            updateStatusIcon()
            timetable = file.timetable
            driver = Driver()
            retryRebirthAt = 0
            renewal = nil
            resetCues()
            clearHistorySelection()
            impactAt = .infinity
            presentation = PresentationPositions()
            savedLaunch = file.savedLaunch
            lastToast = "已回到第 \(world.epoch) 纪第 \(world.day) 日，灾变尚未发生。"
            objectWillChange.send()
            return true
        } catch {
            lastToast = "未恢复，当前文明保持原样。\(error.localizedDescription)"
            return false
        }
    }
}
