from pathlib import Path
import re

root = Path(__file__).parent
template = Path(r"D:/GitHub/MyFood/myfood-ios/ios/App/App.xcodeproj/project.pbxproj")
text = template.read_text(encoding="utf-8-sig")

def section(name, body):
    global text
    pattern = rf"/\* Begin {name} section \*/.*?/\* End {name} section \*/"
    text = re.sub(pattern, f"/* Begin {name} section */\n{body}\n/* End {name} section */", text, flags=re.S)

section("PBXBuildFile", """		AA00002000000000000000AAB /* YouTubeMusicApp.swift in Sources */ = {isa = PBXBuildFile; fileRef = AA00002000000000000000AAA /* YouTubeMusicApp.swift */; };
		AA00001200000000000000AAB /* TestHarness.swift in Sources */ = {isa = PBXBuildFile; fileRef = AA00001200000000000000AAA /* TestHarness.swift */; };
		504EC30F1FED79650016851F /* Assets.xcassets in Resources */ = {isa = PBXBuildFile; fileRef = 504EC30E1FED79650016851F /* Assets.xcassets */; };
		504EC3121FED79650016851F /* LaunchScreen.storyboard in Resources */ = {isa = PBXBuildFile; fileRef = 504EC3101FED79650016851F /* LaunchScreen.storyboard */; };""")

section("PBXFileReference", """		AA00002000000000000000AAA /* YouTubeMusicApp.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = YouTubeMusicApp.swift; sourceTree = "<group>"; };
		AA00001200000000000000AAA /* TestHarness.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = TestHarness.swift; sourceTree = "<group>"; };
		504EC3041FED79650016851F /* YouTubeMusic.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = YouTubeMusic.app; sourceTree = BUILT_PRODUCTS_DIR; };
		504EC30E1FED79650016851F /* Assets.xcassets */ = {isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; };
		504EC3101FED79650016851F /* LaunchScreen.storyboard */ = {isa = PBXFileReference; lastKnownFileType = file.storyboard; name = LaunchScreen; path = Base.lproj/LaunchScreen.storyboard; sourceTree = "<group>"; };
		504EC3131FED79650016851F /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; };""")

section("PBXGroup", """		504EC2FB1FED79650016851F = {
			isa = PBXGroup;
			children = (
				504EC3061FED79650016851F /* App */,
				504EC3051FED79650016851F /* Products */,
			);
			sourceTree = "<group>";
		};
		504EC3051FED79650016851F /* Products */ = {
			isa = PBXGroup;
			children = (504EC3041FED79650016851F /* YouTubeMusic.app */);
			name = Products;
			sourceTree = "<group>";
		};
		504EC3061FED79650016851F /* App */ = {
			isa = PBXGroup;
			children = (
				504EC30E1FED79650016851F /* Assets.xcassets */,
				504EC3101FED79650016851F /* LaunchScreen.storyboard */,
				504EC3131FED79650016851F /* Info.plist */,
				AA00002000000000000000AAA /* YouTubeMusicApp.swift */,
				AA00001200000000000000AAA /* TestHarness.swift */,
			);
			path = App;
			sourceTree = "<group>";
		};""")

text = re.sub(r"504EC3001FED79650016851F /\* Sources \*/ = \{.*?\n\t\t\};", """		504EC3001FED79650016851F /* Sources */ = {
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				AA00002000000000000000AAB /* YouTubeMusicApp.swift in Sources */,
				AA00001200000000000000AAB /* TestHarness.swift in Sources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};""", text, flags=re.S)
text = re.sub(r"504EC3021FED79650016851F /\* Resources \*/ = \{.*?\n\t\t\};", """		504EC3021FED79650016851F /* Resources */ = {
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				504EC3121FED79650016851F /* LaunchScreen.storyboard in Resources */,
				504EC30F1FED79650016851F /* Assets.xcassets in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};""", text, flags=re.S)

text = text.replace("/* App.app */", "/* YouTubeMusic.app */")
text = text.replace("name = App;", "name = YouTubeMusic;", 1)
text = text.replace("productName = App;", "productName = YouTubeMusic;")
text = text.replace("PRODUCT_BUNDLE_IDENTIFIER = com.tokeiyo929.myfood;", "PRODUCT_BUNDLE_IDENTIFIER = com.example.youtubeMusic;")
text = text.replace("path = App.app;", "path = YouTubeMusic.app;")
text = text.replace("MARKETING_VERSION = 1.0;", "MARKETING_VERSION = 1.0;")

out = root / "ios/App/App.xcodeproj/project.pbxproj"
out.write_text(text, encoding="utf-8")
