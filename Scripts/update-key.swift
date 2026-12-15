// Run only on the release Mac, using the system Swift interpreter.
// Never export the private key. The only outputs are a public key or signed metadata.
import CryptoKit
import Foundation
import LocalAuthentication
import Security

enum SigningError: Error {
    case keychain(OSStatus)
    case mismatchedKey
    case usage
}

func signingKey(create: Bool) throws -> Curve25519.Signing.PrivateKey {
    let identity = [kSecClass as String:kSecClassGenericPassword,
                    kSecAttrService as String:"com.pixel-life.weibay.updates.ed25519" as CFString,
                    kSecAttrAccount as String:"10166/pixel-life" as CFString]
    let context = LAContext()
    context.interactionNotAllowed = true
    var query: [String:Any] = identity
    query[kSecUseAuthenticationContext as String] = context
    query[kSecReturnData as String] = true
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary,&result)
    if status == errSecSuccess, let data = result as? Data {
        return try Curve25519.Signing.PrivateKey(rawRepresentation:data)
    }
    guard create && status == errSecItemNotFound else { throw SigningError.keychain(status) }
    let key = Curve25519.Signing.PrivateKey()
    var item: [String:Any] = identity
    item[kSecAttrLabel as String] = "一寸文明 · Pixel Life 发布签名 (Ed25519)"
    item[kSecValueData as String] = key.rawRepresentation
    item[kSecUseAuthenticationContext as String] = context
    let added = SecItemAdd(item as CFDictionary,nil)
    guard added == errSecSuccess else { throw SigningError.keychain(added) }
    return key
}

func run() throws {
    let args = CommandLine.arguments
    guard args.count == 2 || args.count == 5 else { throw SigningError.usage }
    let create = args.count == 2 && args[1] == "--create"
    let key = try signingKey(create:create)
    let publicKey = key.publicKey.rawRepresentation.base64EncodedString()
    if create || args[1] == "--public" {
        print(publicKey)
        return
    }
    guard args.count == 5, args[1] == "--sign" else { throw SigningError.usage }
    guard publicKey == args[2] else { throw SigningError.mismatchedKey }
    let payload = try Data(contentsOf:URL(fileURLWithPath:args[3]))
    let signature = try key.signature(for:payload)
    let envelope = ["payload":payload.base64EncodedString(),"signature":signature.base64EncodedString()]
    let data = try JSONEncoder().encode(envelope)
    try data.write(to:URL(fileURLWithPath:args[4]),options:.atomic)
}

do { try run() }
catch {
    FileHandle.standardError.write(Data("无法签署更新清单。\(error)\n".utf8))
    exit(1)
}
