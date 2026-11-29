from pathlib import Path

text = '''// !$*UTF8*$!
{
 archiveVersion = 1;
 classes = { };
 objectVersion = 60;
 objects = {
/* Begin PBXBuildFile section */
  AA00000000000000000000AA1 /* YouTubeMusicApp.swift in Sources */ = {isa = PBXBuildFile; fileRef = AA00000000000000000000AA1 /* YouTubeMusicApp.swift */; };
  AA00000000000000000000AA2 /* TestHarness.swift in Sources */ = {isa = PBXBuildFile; fileRef = AA00000000000000000000AA2 /* TestHarness.swift */; };
  AA00000000000000000000AA3 /* Assets.xcassets in Resources */ = {isa = PBXBuildFile; fileRef = AA00000000000000000000AA3 /* Assets.xcassets */; };
/* End PBXBuildFile section */
/* Begin PBXFileReference section */
  AA00000000000000000000AA1 /* YouTubeMusicApp.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = YouTubeMusicApp.swift; sourceTree = "<group>"; };
  AA00000000000000000000AA2 /* TestHarness.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = TestHarness.swift; sourceTree = "<group>"; };
  AA00000000000000000000AA3 /* Assets.xcassets */ = {isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; };
  AA00000000000000000000AA4 /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; };
  AA00000000000000000000AA5 /* YouTubeMusic.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = YouTubeMusic.app; sourceTree = BUILT_PRODUCTS_DIR; };
/* End PBXFileReference section */
/* Begin PBXFrameworksBuildPhase section */
  AA00000000000000000000AA1 /* Frameworks */ = {isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };
/* End PBXFrameworksBuildPhase section */
/* Begin PBXGroup section */
  AA00000000000000000000AA1 = {isa = PBXGroup; children = (AA00000000000000000000AA2, AA00000000000000000000AA3); sourceTree = "<group>"; };
  AA00000000000000000000AA2 /* App */ = {isa = PBXGroup; children = (AA00000000000000000000AA3, AA00000000000000000000AA4, AA00000000000000000000AA1, AA00000000000000000000AA2); path = App; sourceTree = "<group>"; };
  AA00000000000000000000AA3 /* Products */ = {isa = PBXGroup; children = (AA00000000000000000000AA5); name = Products; sourceTree = "<group>"; };
/* End PBXGroup section */
/* Begin PBXNativeTarget section */
  AA00000000000000000000AA1 /* YouTubeMusic */ = {isa = PBXNativeTarget; buildConfigurationList = AA00000000000000000000AA2; buildPhases = (S00000000000000000000001, AA00000000000000000000AA1, AA00000000000000000000AA1); buildRules = (); dependencies = (); name = YouTubeMusic; productName = YouTubeMusic; productReference = AA00000000000000000000AA5; productType = "com.apple.product-type.application"; };
/* End PBXNativeTarget section */
/* Begin PBXProject section */
  AA00000000000000000000AA1 /* Project object */ = {isa = PBXProject; attributes = { LastUpgradeCheck = 1500; TargetAttributes = { AA00000000000000000000AA1 = { CreatedOnToolsVersion = 15.0; }; }; }; buildConfigurationList = AA00000000000000000000AA1; compatibilityVersion = "Xcode 14.0"; developmentRegion = en; hasScannedForEncodings = 0; mainGroup = AA00000000000000000000AA1; productRefGroup = AA00000000000000000000AA3; projectDirPath = ""; projectRoot = ""; targets = (AA00000000000000000000AA1); };
/* End PBXProject section */
/* Begin PBXResourcesBuildPhase section */
  AA00000000000000000000AA1 /* Resources */ = {isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = (AA00000000000000000000AA3); runOnlyForDeploymentPostprocessing = 0; };
/* End PBXResourcesBuildPhase section */
/* Begin PBXSourcesBuildPhase section */
  S00000000000000000000001 /* Sources */ = {isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = (AA00000000000000000000AA1, AA00000000000000000000AA2); runOnlyForDeploymentPostprocessing = 0; };
/* End PBXSourcesBuildPhase section */
/* Begin XCBuildConfiguration section */
  C00000000000000000000001 /* Debug */ = {isa = XCBuildConfiguration; buildSettings = { ALWAYS_SEARCH_USER_PATHS = NO; ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon; INFOPLIST_FILE = App/Info.plist; IPHONEOS_DEPLOYMENT_TARGET = 17.0; PRODUCT_BUNDLE_IDENTIFIER = com.example.youtubeMusic; PRODUCT_NAME = "$(TARGET_NAME)"; SDKROOT = iphoneos; SWIFT_VERSION = 5.0; TARGETED_DEVICE_FAMILY = "1,2"; }; name = Debug; };
  C00000000000000000000002 /* Release */ = {isa = XCBuildConfiguration; buildSettings = { ALWAYS_SEARCH_USER_PATHS = NO; ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon; INFOPLIST_FILE = App/Info.plist; IPHONEOS_DEPLOYMENT_TARGET = 17.0; PRODUCT_BUNDLE_IDENTIFIER = com.example.youtubeMusic; PRODUCT_NAME = "$(TARGET_NAME)"; SDKROOT = iphoneos; SWIFT_COMPILATION_MODE = wholemodule; SWIFT_VERSION = 5.0; TARGETED_DEVICE_FAMILY = "1,2"; }; name = Release; };
  C00000000000000000000003 /* Debug */ = {isa = XCBuildConfiguration; buildSettings = { ALWAYS_SEARCH_USER_PATHS = NO; SWIFT_VERSION = 5.0; }; name = Debug; };
  C00000000000000000000004 /* Release */ = {isa = XCBuildConfiguration; buildSettings = { ALWAYS_SEARCH_USER_PATHS = NO; SWIFT_VERSION = 5.0; }; name = Release; };
/* End XCBuildConfiguration section */
/* Begin XCConfigurationList section */
  AA00000000000000000000AA1 = {isa = XCConfigurationList; buildConfigurations = (C00000000000000000000003, C00000000000000000000004); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; };
  AA00000000000000000000AA2 = {isa = XCConfigurationList; buildConfigurations = (C00000000000000000000001, C00000000000000000000002); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; };
/* End XCConfigurationList section */
 };
 rootObject = AA00000000000000000000AA1 /* Project object */;
}
'''
Path('ios/App/App.xcodeproj/project.pbxproj').write_text(text, encoding='utf-8')

