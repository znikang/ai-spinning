#!/bin/bash
set -euo pipefail
project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
release_dir="$project_root/build/app-store"
mkdir -p "$release_dir"
xcodebuild -project "$project_root/ios/AiSpinningRelease.xcodeproj" -scheme AiSpinningRelease -configuration Release -destination 'generic/platform=iOS' -archivePath "$release_dir/AiSpinning.xcarchive" -allowProvisioningUpdates archive
xcodebuild -exportArchive -archivePath "$release_dir/AiSpinning.xcarchive" -exportOptionsPlist "$project_root/ios/AiSpinningRelease/export_options.plist" -exportPath "$release_dir/export" -allowProvisioningUpdates
printf '\nApp Store IPA: %s\n' "$release_dir/export/AiSpinningRelease.ipa"
