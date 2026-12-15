#!/usr/bin/env python3
"""Write a conventional, dependency-free Xcode project with deterministic IDs."""
from hashlib import sha1
import json
from pathlib import Path
import sys

repo = Path(__file__).resolve().parent.parent
dest = repo / "PixelLife.xcodeproj"
dest.mkdir(exist_ok=True)
check = "--check" in sys.argv
objects = {}


def uid(name):
    return sha1(("weibay:" + name).encode("utf-8")).hexdigest().upper()[:24]


def add(name, isa, /, **kwargs):
    key = uid(name)
    assert key not in objects, name
    objects[key] = {"isa": isa, **kwargs}
    return key


def emit(path, body):
    if check:
        if not path.exists() or path.read_text(encoding="utf-8") != body:
            sys.exit(f"Out of date: {path.relative_to(repo)}. Run python3 Scripts/project.py.")
    else:
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_text(body, encoding="utf-8")


def config(owner, settings):
    refs = []
    for mode in ["Debug", "Release"]:
        values = dict(settings)
        if owner == "project":
            values.update(
                SWIFT_OPTIMIZATION_LEVEL="-O" if mode == "Release" else "-Onone",
                SWIFT_ACTIVE_COMPILATION_CONDITIONS="DEBUG $(inherited)" if mode == "Debug" else "$(inherited)",
                SWIFT_COMPILATION_MODE="wholemodule" if mode == "Release" else "singlefile",
                ONLY_ACTIVE_ARCH="YES" if mode == "Debug" else "NO",
                DEBUG_INFORMATION_FORMAT="dwarf" if mode == "Debug" else "dwarf-with-dsym",
                ENABLE_TESTABILITY="YES" if mode == "Debug" else "NO",
            )
        refs.append(add(f"{owner}-{mode}", "XCBuildConfiguration", buildSettings=values, name=mode))
    return add(f"{owner}-configs", "XCConfigurationList", buildConfigurations=refs,
               defaultConfigurationIsVisible=0, defaultConfigurationName="Release")


def file(path, kind):
    return add(path, "PBXFileReference", lastKnownFileType=kind, path=path, sourceTree="<group>")


def build_file(owner, ref):
    return add(owner + "-" + ref, "PBXBuildFile", fileRef=ref)


def phase(owner, name, files):
    return add(owner + "-" + name, "PBX" + name + "BuildPhase", buildActionMask=2147483647,
               files=files, runOnlyForDeploymentPostprocessing=0)


def dependency(owner, dep):
    proxy = add(owner + "-" + dep + "-proxy", "PBXContainerItemProxy",
                containerPortal=uid("project"), proxyType=1,
                remoteGlobalIDString=uid(dep), remoteInfo=dep)
    return add(owner + "-" + dep + "-dependency", "PBXTargetDependency",
               target=uid(dep), targetProxy=proxy)


icon = file("Resources/AppIcon.icns", "image.icns")
plist = file("Resources/Info.plist", "text.plist.xml")
resources = add("Resources", "PBXGroup", children=[icon, plist], name="Resources", sourceTree="<group>")
targets = {
    "WorldCore": [],
    "ReleaseKit": [],
    "PixelArt": ["WorldCore"],
    "PixelLife": ["PixelArt", "WorldCore", "ReleaseKit"],
    "PixelCheck": ["PixelArt", "WorldCore"],
    "PixelLifeTests": ["PixelArt", "WorldCore", "ReleaseKit"],
}
products = {}
groups = []
for name, deps in targets.items():
    directory = "Tests" if name == "PixelLifeTests" else "Sources"
    sources = sorted((repo / directory / name).glob("[!._]*.swift"))
    refs = [file(str(p.relative_to(repo)), "sourcecode.swift") for p in sources]
    groups.append(add(name + "-group", "PBXGroup", children=refs, name=name, sourceTree="<group>"))
    settings = dict(PRODUCT_NAME=name, PRODUCT_MODULE_NAME=name,
                    SWIFT_VERSION="6.0", CODE_SIGN_IDENTITY="-")
    phases = [phase(name, "Sources", [build_file(name, r) for r in refs]),
              phase(name, "Frameworks", [build_file(name, products[lib]) for lib in deps])]
    if name == "PixelLife":
        settings.update(INFOPLIST_FILE="Resources/Info.plist", GENERATE_INFOPLIST_FILE="NO",
                        PRODUCT_BUNDLE_IDENTIFIER="com.pixel-life.weibay",
                        LD_RUNPATH_SEARCH_PATHS=["$(inherited)", "@executable_path/../Frameworks"],
                        ENABLE_HARDENED_RUNTIME="YES", COMBINE_HIDPI_IMAGES="YES")
        product = name + ".app"
        kind = "wrapper.application"
        product_type = "application"
        phases.append(phase(name, "Resources", [build_file(name, icon)]))
    elif name == "PixelLifeTests":
        product, kind, product_type = name + ".xctest", "wrapper.cfbundle", "bundle.unit-test"
        settings.update(SKIP_INSTALL="YES", GENERATE_INFOPLIST_FILE="YES",
                        PRODUCT_BUNDLE_IDENTIFIER="com.pixel-life.weibay.tests",
                        LD_RUNPATH_SEARCH_PATHS=["$(inherited)", "@loader_path/../Frameworks"],
                        TEST_HOST="", BUNDLE_LOADER="")
    elif name == "PixelCheck":
        product, kind, product_type = name, "compiled.mach-o.executable", "tool"
        settings.update(SKIP_INSTALL="YES")
    else:
        product, kind, product_type = "lib" + name + ".a", "archive.ar", "library.static"
        settings.update(DEFINES_MODULE="YES", SKIP_INSTALL="YES", SWIFT_INSTALL_OBJC_HEADER="NO")
    products[name] = add(name + "-product", "PBXFileReference", explicitFileType=kind,
                         includeInIndex=0, path=product, sourceTree="BUILT_PRODUCTS_DIR")
    add(name, "PBXNativeTarget", buildConfigurationList=config(name, settings),
        buildPhases=phases, buildRules=[], dependencies=[dependency(name, dep) for dep in deps],
        name=name, productName=name, productReference=products[name],
        productType="com.apple.product-type." + product_type)

product_group = add("products", "PBXGroup", children=list(products.values()), name="Products", sourceTree="<group>")
files = [file("README.md", "net.daringfireball.markdown"), file("Package.swift", "sourcecode.swift")]
main = add("root", "PBXGroup", children=groups + [resources, *files, product_group], sourceTree="<group>")
project_config = config("project", dict(SDKROOT="macosx", MACOSX_DEPLOYMENT_TARGET="14.0",
                         SWIFT_VERSION="6.0", SWIFT_STRICT_CONCURRENCY="complete",
                         CLANG_ENABLE_MODULES="YES", CLANG_ENABLE_OBJC_ARC="YES",
                         ALWAYS_SEARCH_USER_PATHS="NO", ENABLE_USER_SCRIPT_SANDBOXING="YES"))
project = add("project", "PBXProject", attributes={"BuildIndependentTargetsInParallel": "YES",
              "LastSwiftUpdateCheck": "1600", "LastUpgradeCheck": "1600"},
              buildConfigurationList=project_config, compatibilityVersion="Xcode 14.0",
              developmentRegion="zh-Hans", hasScannedForEncodings=0, knownRegions=["zh-Hans", "en", "Base"],
              mainGroup=main, productRefGroup=product_group, projectDirPath="", projectRoot="",
              targets=[uid(n) for n in ["PixelLife", "WorldCore", "PixelArt", "ReleaseKit", "PixelCheck", "PixelLifeTests"]])


def serialize(v, depth=0):
    if isinstance(v, dict):
        children = [("\t" * (depth + 1)) + k + " = " + serialize(val, depth + 1) + ";" for k, val in v.items()]
        return "{\n" + "\n".join(children) + "\n" + "\t" * depth + "}"
    if isinstance(v, list):
        return "(" + ", ".join(serialize(child, depth + 1) for child in v) + ")"
    if isinstance(v, str) and v.isalnum():
        return v
    return json.dumps(v, ensure_ascii=False)


pbx = dict(archiveVersion=1, classes={}, objectVersion=56, objects=objects, rootObject=project)
emit(dest / "project.pbxproj", "// !$*UTF8*$!\n" + serialize(pbx) + "\n")
ref = f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid("PixelLife")}" BuildableName="PixelLife.app" BlueprintName="PixelLife" ReferencedContainer="container:PixelLife.xcodeproj"/>'
test_ref = f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid("PixelLifeTests")}" BuildableName="PixelLifeTests.xctest" BlueprintName="PixelLifeTests" ReferencedContainer="container:PixelLife.xcodeproj"/>'
emit(dest / "xcshareddata/xcschemes/PixelLife.xcscheme", f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
   <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
             {ref}
         </BuildActionEntry>
         <BuildActionEntry buildForTesting="YES" buildForRunning="NO" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="NO">
             {test_ref}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration="Debug" shouldUseLaunchSchemeArgsEnv="YES">
      <Testables><TestableReference skipped="NO">{test_ref}</TestableReference></Testables>
   </TestAction>
   <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="NO">
      <BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration="Debug"/>
   <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
""")
