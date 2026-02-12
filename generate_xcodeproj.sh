#!/bin/zsh
set -euo pipefail

PROJECT_NAME="PenTogether"
PROJECT_DIR="${PROJECT_NAME}.xcodeproj"
PBXPROJ_PATH="${PROJECT_DIR}/project.pbxproj"

swift_files=(
  "PenTogether/App/PenTogetherApp.swift"
  "PenTogether/Models/Visibility.swift"
  "PenTogether/Models/Entry.swift"
  "PenTogether/Models/ReminderSettings.swift"
  "PenTogether/Models/Group.swift"
  "PenTogether/Services/Protocols/GroupService.swift"
  "PenTogether/Services/Protocols/SocialFeedService.swift"
  "PenTogether/Services/AppStore.swift"
  "PenTogether/Services/SupabaseConfig.swift"
  "PenTogether/Services/SupabaseClient.swift"
  "PenTogether/Services/NotificationService.swift"
  "PenTogether/Services/LocalMockGroupService.swift"
  "PenTogether/Services/LocalMockFeedService.swift"
  "PenTogether/Services/ExportService.swift"
  "PenTogether/Views/ContentView.swift"
  "PenTogether/Views/Today/TodayView.swift"
  "PenTogether/Views/Auth/AuthView.swift"
  "PenTogether/Views/Create/CreateEntryView.swift"
  "PenTogether/Views/Create/DocumentScannerView.swift"
  "PenTogether/Views/Feed/FeedView.swift"
  "PenTogether/Views/Feed/FeedEntryRow.swift"
  "PenTogether/Views/Memories/MemoriesView.swift"
  "PenTogether/Views/Memories/CalendarGridView.swift"
  "PenTogether/Views/Memories/DayEntriesView.swift"
  "PenTogether/Views/Settings/SettingsView.swift"
  "PenTogether/Views/Groups/GroupsView.swift"
  "PenTogether/Views/Components/AppTheme.swift"
  "PenTogether/Views/Components/PhotoPickerView.swift"
  "PenTogether/Views/Components/EntryCardView.swift"
  "PenTogether/Views/Components/SealedEntryView.swift"
  "PenTogether/Views/Components/ShareSheetView.swift"
)

resource_files=(
  "PenTogether/Assets.xcassets"
)

plist_file="PenTogether/Info.plist"

next_id=1
generated_id=""
gen_id() {
  generated_id=$(printf "A1%022X" "$next_id")
  next_id=$((next_id + 1))
}

gen_id; project_id=$generated_id
gen_id; main_group_id=$generated_id
gen_id; products_group_id=$generated_id
gen_id; target_id=$generated_id
gen_id; product_ref_id=$generated_id
gen_id; sources_phase_id=$generated_id
gen_id; frameworks_phase_id=$generated_id
gen_id; resources_phase_id=$generated_id
gen_id; project_config_list_id=$generated_id
gen_id; target_config_list_id=$generated_id
gen_id; project_debug_config_id=$generated_id
gen_id; project_release_config_id=$generated_id
gen_id; target_debug_config_id=$generated_id
gen_id; target_release_config_id=$generated_id
gen_id; plist_ref_id=$generated_id

typeset -A file_refs
typeset -A build_files

for f in "${swift_files[@]}" "${resource_files[@]}"; do
  gen_id; file_refs[$f]=$generated_id
  gen_id; build_files[$f]=$generated_id
done

mkdir -p "$PROJECT_DIR"

{
  echo "// !\$*UTF8*\$!"
  echo "{"
  echo "\tarchiveVersion = 1;"
  echo "\tclasses = {};"
  echo "\tobjectVersion = 60;"
  echo "\tobjects = {"
  echo
  echo "/* Begin PBXBuildFile section */"
  for f in "${swift_files[@]}"; do
    bn=$(basename "$f")
    echo "\t\t${build_files[$f]} /* ${bn} in Sources */ = {isa = PBXBuildFile; fileRef = ${file_refs[$f]} /* ${bn} */; };"
  done
  for f in "${resource_files[@]}"; do
    bn=$(basename "$f")
    echo "\t\t${build_files[$f]} /* ${bn} in Resources */ = {isa = PBXBuildFile; fileRef = ${file_refs[$f]} /* ${bn} */; };"
  done
  echo "/* End PBXBuildFile section */"
  echo

  echo "/* Begin PBXFileReference section */"
  echo "\t\t${product_ref_id} /* ${PROJECT_NAME}.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = ${PROJECT_NAME}.app; sourceTree = BUILT_PRODUCTS_DIR; };"
  echo "\t\t${plist_ref_id} /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = ${plist_file}; sourceTree = \"<group>\"; };"
  for f in "${swift_files[@]}"; do
    bn=$(basename "$f")
    echo "\t\t${file_refs[$f]} /* ${bn} */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = ${f}; sourceTree = \"<group>\"; };"
  done
  for f in "${resource_files[@]}"; do
    bn=$(basename "$f")
    echo "\t\t${file_refs[$f]} /* ${bn} */ = {isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = ${f}; sourceTree = \"<group>\"; };"
  done
  echo "/* End PBXFileReference section */"
  echo

  echo "/* Begin PBXFrameworksBuildPhase section */"
  echo "\t\t${frameworks_phase_id} /* Frameworks */ = {"
  echo "\t\t\tisa = PBXFrameworksBuildPhase;"
  echo "\t\t\tbuildActionMask = 2147483647;"
  echo "\t\t\tfiles = ("
  echo "\t\t\t);"
  echo "\t\t\trunOnlyForDeploymentPostprocessing = 0;"
  echo "\t\t};"
  echo "/* End PBXFrameworksBuildPhase section */"
  echo

  echo "/* Begin PBXGroup section */"
  echo "\t\t${main_group_id} = {"
  echo "\t\t\tisa = PBXGroup;"
  echo "\t\t\tchildren = ("
  echo "\t\t\t\t${plist_ref_id} /* Info.plist */,"
  for f in "${swift_files[@]}" "${resource_files[@]}"; do
    bn=$(basename "$f")
    echo "\t\t\t\t${file_refs[$f]} /* ${bn} */,"
  done
  echo "\t\t\t\t${products_group_id} /* Products */,"
  echo "\t\t\t);"
  echo "\t\t\tsourceTree = \"<group>\";"
  echo "\t\t};"

  echo "\t\t${products_group_id} /* Products */ = {"
  echo "\t\t\tisa = PBXGroup;"
  echo "\t\t\tchildren = ("
  echo "\t\t\t\t${product_ref_id} /* ${PROJECT_NAME}.app */,"
  echo "\t\t\t);"
  echo "\t\t\tname = Products;"
  echo "\t\t\tsourceTree = \"<group>\";"
  echo "\t\t};"
  echo "/* End PBXGroup section */"
  echo

  echo "/* Begin PBXNativeTarget section */"
  echo "\t\t${target_id} /* ${PROJECT_NAME} */ = {"
  echo "\t\t\tisa = PBXNativeTarget;"
  echo "\t\t\tbuildConfigurationList = ${target_config_list_id} /* Build configuration list for PBXNativeTarget \"${PROJECT_NAME}\" */;"
  echo "\t\t\tbuildPhases = ("
  echo "\t\t\t\t${sources_phase_id} /* Sources */,"
  echo "\t\t\t\t${frameworks_phase_id} /* Frameworks */,"
  echo "\t\t\t\t${resources_phase_id} /* Resources */,"
  echo "\t\t\t);"
  echo "\t\t\tbuildRules = ("
  echo "\t\t\t);"
  echo "\t\t\tdependencies = ("
  echo "\t\t\t);"
  echo "\t\t\tname = ${PROJECT_NAME};"
  echo "\t\t\tproductName = ${PROJECT_NAME};"
  echo "\t\t\tproductReference = ${product_ref_id} /* ${PROJECT_NAME}.app */;"
  echo "\t\t\tproductType = \"com.apple.product-type.application\";"
  echo "\t\t};"
  echo "/* End PBXNativeTarget section */"
  echo

  echo "/* Begin PBXProject section */"
  echo "\t\t${project_id} /* Project object */ = {"
  echo "\t\t\tisa = PBXProject;"
  echo "\t\t\tattributes = {"
  echo "\t\t\t\tBuildIndependentTargetsInParallel = 1;"
  echo "\t\t\t\tLastUpgradeCheck = 1640;"
  echo "\t\t\t\tTargetAttributes = {"
  echo "\t\t\t\t\t${target_id} = {"
  echo "\t\t\t\t\t\tCreatedOnToolsVersion = 16.4;"
  echo "\t\t\t\t\t};"
  echo "\t\t\t\t};"
  echo "\t\t\t};"
  echo "\t\t\tbuildConfigurationList = ${project_config_list_id} /* Build configuration list for PBXProject \"${PROJECT_NAME}\" */;"
  echo "\t\t\tcompatibilityVersion = \"Xcode 14.0\";"
  echo "\t\t\tdevelopmentRegion = en;"
  echo "\t\t\thasScannedForEncodings = 0;"
  echo "\t\t\tknownRegions = ("
  echo "\t\t\t\ten,"
  echo "\t\t\t\tBase,"
  echo "\t\t\t);"
  echo "\t\t\tmainGroup = ${main_group_id};"
  echo "\t\t\tproductRefGroup = ${products_group_id} /* Products */;"
  echo "\t\t\tprojectDirPath = \"\";"
  echo "\t\t\tprojectRoot = \"\";"
  echo "\t\t\ttargets = ("
  echo "\t\t\t\t${target_id} /* ${PROJECT_NAME} */,"
  echo "\t\t\t);"
  echo "\t\t};"
  echo "/* End PBXProject section */"
  echo

  echo "/* Begin PBXResourcesBuildPhase section */"
  echo "\t\t${resources_phase_id} /* Resources */ = {"
  echo "\t\t\tisa = PBXResourcesBuildPhase;"
  echo "\t\t\tbuildActionMask = 2147483647;"
  echo "\t\t\tfiles = ("
  for f in "${resource_files[@]}"; do
    bn=$(basename "$f")
    echo "\t\t\t\t${build_files[$f]} /* ${bn} in Resources */,"
  done
  echo "\t\t\t);"
  echo "\t\t\trunOnlyForDeploymentPostprocessing = 0;"
  echo "\t\t};"
  echo "/* End PBXResourcesBuildPhase section */"
  echo

  echo "/* Begin PBXSourcesBuildPhase section */"
  echo "\t\t${sources_phase_id} /* Sources */ = {"
  echo "\t\t\tisa = PBXSourcesBuildPhase;"
  echo "\t\t\tbuildActionMask = 2147483647;"
  echo "\t\t\tfiles = ("
  for f in "${swift_files[@]}"; do
    bn=$(basename "$f")
    echo "\t\t\t\t${build_files[$f]} /* ${bn} in Sources */,"
  done
  echo "\t\t\t);"
  echo "\t\t\trunOnlyForDeploymentPostprocessing = 0;"
  echo "\t\t};"
  echo "/* End PBXSourcesBuildPhase section */"
  echo

  echo "/* Begin XCBuildConfiguration section */"
  echo "\t\t${project_debug_config_id} /* Debug */ = {"
  echo "\t\t\tisa = XCBuildConfiguration;"
  echo "\t\t\tbuildSettings = {"
  echo "\t\t\t\tCLANG_ENABLE_MODULES = YES;"
  echo "\t\t\t\tCOPY_PHASE_STRIP = NO;"
  echo "\t\t\t\tGCC_OPTIMIZATION_LEVEL = 0;"
  echo "\t\t\t\tSWIFT_VERSION = 5.0;"
  echo "\t\t\t};"
  echo "\t\t\tname = Debug;"
  echo "\t\t};"

  echo "\t\t${project_release_config_id} /* Release */ = {"
  echo "\t\t\tisa = XCBuildConfiguration;"
  echo "\t\t\tbuildSettings = {"
  echo "\t\t\t\tCLANG_ENABLE_MODULES = YES;"
  echo "\t\t\t\tCOPY_PHASE_STRIP = NO;"
  echo "\t\t\t\tSWIFT_VERSION = 5.0;"
  echo "\t\t\t};"
  echo "\t\t\tname = Release;"
  echo "\t\t};"

  echo "\t\t${target_debug_config_id} /* Debug */ = {"
  echo "\t\t\tisa = XCBuildConfiguration;"
  echo "\t\t\tbuildSettings = {"
  echo "\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;"
  echo "\t\t\t\tCODE_SIGN_STYLE = Automatic;"
  echo "\t\t\t\tCURRENT_PROJECT_VERSION = 1;"
  echo "\t\t\t\tGENERATE_INFOPLIST_FILE = NO;"
  echo "\t\t\t\tINFOPLIST_FILE = ${plist_file};"
  echo "\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;"
  echo '\t\t\t\tLD_RUNPATH_SEARCH_PATHS = ("$(inherited)", "@executable_path/Frameworks");'
  echo "\t\t\t\tMARKETING_VERSION = 1.0;"
  echo "\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.yourcompany.PenTogether;"
  echo '\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";'
  echo "\t\t\t\tSDKROOT = iphoneos;"
  echo "\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;"
  echo "\t\t\t\tSWIFT_VERSION = 5.0;"
  echo "\t\t\t\tTARGETED_DEVICE_FAMILY = \"1,2\";"
  echo "\t\t\t};"
  echo "\t\t\tname = Debug;"
  echo "\t\t};"

  echo "\t\t${target_release_config_id} /* Release */ = {"
  echo "\t\t\tisa = XCBuildConfiguration;"
  echo "\t\t\tbuildSettings = {"
  echo "\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;"
  echo "\t\t\t\tCODE_SIGN_STYLE = Automatic;"
  echo "\t\t\t\tCURRENT_PROJECT_VERSION = 1;"
  echo "\t\t\t\tGENERATE_INFOPLIST_FILE = NO;"
  echo "\t\t\t\tINFOPLIST_FILE = ${plist_file};"
  echo "\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;"
  echo '\t\t\t\tLD_RUNPATH_SEARCH_PATHS = ("$(inherited)", "@executable_path/Frameworks");'
  echo "\t\t\t\tMARKETING_VERSION = 1.0;"
  echo "\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.yourcompany.PenTogether;"
  echo '\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";'
  echo "\t\t\t\tSDKROOT = iphoneos;"
  echo "\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;"
  echo "\t\t\t\tSWIFT_VERSION = 5.0;"
  echo "\t\t\t\tTARGETED_DEVICE_FAMILY = \"1,2\";"
  echo "\t\t\t};"
  echo "\t\t\tname = Release;"
  echo "\t\t};"
  echo "/* End XCBuildConfiguration section */"
  echo

  echo "/* Begin XCConfigurationList section */"
  echo "\t\t${project_config_list_id} /* Build configuration list for PBXProject \"${PROJECT_NAME}\" */ = {"
  echo "\t\t\tisa = XCConfigurationList;"
  echo "\t\t\tbuildConfigurations = ("
  echo "\t\t\t\t${project_debug_config_id} /* Debug */,"
  echo "\t\t\t\t${project_release_config_id} /* Release */,"
  echo "\t\t\t);"
  echo "\t\t\tdefaultConfigurationIsVisible = 0;"
  echo "\t\t\tdefaultConfigurationName = Release;"
  echo "\t\t};"

  echo "\t\t${target_config_list_id} /* Build configuration list for PBXNativeTarget \"${PROJECT_NAME}\" */ = {"
  echo "\t\t\tisa = XCConfigurationList;"
  echo "\t\t\tbuildConfigurations = ("
  echo "\t\t\t\t${target_debug_config_id} /* Debug */,"
  echo "\t\t\t\t${target_release_config_id} /* Release */,"
  echo "\t\t\t);"
  echo "\t\t\tdefaultConfigurationIsVisible = 0;"
  echo "\t\t\tdefaultConfigurationName = Release;"
  echo "\t\t};"
  echo "/* End XCConfigurationList section */"

  echo "\t};"
  echo "\trootObject = ${project_id} /* Project object */;"
  echo "}"
} > "$PBXPROJ_PATH"

echo "Generated ${PBXPROJ_PATH}"
