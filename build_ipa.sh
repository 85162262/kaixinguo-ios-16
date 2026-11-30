#!/bin/sh
# build_ipa.sh 把本工程（0.10.1）打成一个 IPA。需要 macOS + Xcode 26 + XcodeGen。
#
#   ./build_ipa.sh                       # 未签名 IPA：TrollStore / Sideloadly / AltStore 再签
#   TEAM_ID=ABCDE12345 ./build_ipa.sh    # 用你的团队自动签名，直接出可安装的 IPA
#   AD_HOC=1 TEAM_ID=... ./build_ipa.sh  # 用 Ad Hoc 描述文件导出（设备需在团队里登记）
#   BUILD_NUMBER=19 ./build_ipa.sh        # 覆盖 project.yml 里的构建号
#
# 产物：
#   build/Kaixinguo-<版本>-<构建号>-unsigned.ipa     未签名
#   build/export/Kaixinguo.ipa                        已签名（TEAM_ID 指定时）
set -eu

here=$(cd "$(dirname "$0")" && pwd)
version=$(sed -n 's/^ *MARKETING_VERSION: *"\(.*\)"/\1/p' "$here/project.yml")
number=$(sed -n 's/^ *CURRENT_PROJECT_VERSION: *"\(.*\)"/\1/p' "$here/project.yml")
build=${BUILD_NUMBER:-$number}
out=$here/build
archive=$out/Kaixinguo.xcarchive

[ -n "$version" ] || { echo "读不到 project.yml 里的 MARKETING_VERSION" >&2; exit 1; }
command -v xcodebuild >/dev/null || { echo "没有 xcodebuild：这个脚本要在装了 Xcode 的 Mac 上跑" >&2; exit 1; }
command -v xcodegen >/dev/null || { echo "没有 xcodegen：先 brew install xcodegen" >&2; exit 1; }

echo "[1/3] 生成工程"
(cd "$here" && xcodegen generate --quiet)

rm -rf "$out"
mkdir -p "$out"

echo "[2/3] 归档 $version ($build)"
if [ -n "${TEAM_ID:-}" ]; then
	xcodebuild archive -project "$here/Kaixinguo.xcodeproj" -scheme Kaixinguo -configuration Release \
		-destination 'generic/platform=iOS' -archivePath "$archive" \
		DEVELOPMENT_TEAM="$TEAM_ID" CURRENT_PROJECT_VERSION="$build" \
		-allowProvisioningUpdates -quiet
else
	# 不签名也要 archive：签名相关的开关一律关掉，产出的 .app 直接塞进 Payload。
	xcodebuild archive -project "$here/Kaixinguo.xcodeproj" -scheme Kaixinguo -configuration Release \
		-destination 'generic/platform=iOS' -archivePath "$archive" \
		CURRENT_PROJECT_VERSION="$build" \
		CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
		CODE_SIGN_ENTITLEMENTS="" -quiet
fi

app=$archive/Products/Applications/Kaixinguo.app
[ -d "$app" ] || { echo "归档里没有 Kaixinguo.app：$app" >&2; exit 1; }

echo "[3/3] 打成 IPA"
if [ -n "${TEAM_ID:-}" ]; then
	method=${AD_HOC:+ad-hoc}
	method=${method:-development}
	cat >"$out/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key>
	<string>$method</string>
	<key>signingStyle</key>
	<string>automatic</string>
	<key>teamID</key>
	<string>$TEAM_ID</string>
	<key>stripSwiftSymbols</key>
	<true/>
</dict>
</plist>
PLIST
	xcodebuild -exportArchive -archivePath "$archive" -exportPath "$out/export" \
		-exportOptionsPlist "$out/ExportOptions.plist" -allowProvisioningUpdates -quiet
	echo "已签名 IPA：$out/export/Kaixinguo.ipa（$method）"
else
	rm -rf "$out/Payload"
	mkdir -p "$out/Payload"
	cp -R "$app" "$out/Payload/"
	ipa=$out/Kaixinguo-$version-$build-unsigned.ipa
	rm -f "$ipa"
	(cd "$out" && zip -qry "$ipa" Payload)
	rm -rf "$out/Payload"
	echo "未签名 IPA：$ipa"
fi

# 打出来的包里写的是什么版本，直接读回来确认一遍，别只信 project.yml。
/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Info.plist" 2>/dev/null |
	awk -v v="$version" '{ print "包内 CFBundleShortVersionString = " $0 (($0 == v) ? "" : "（与 project.yml 不一致）") }'
