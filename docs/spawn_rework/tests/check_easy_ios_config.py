#!/usr/bin/env python3
"""Static checks for the easy/福利 iOS build identity and workflow.

Read-only: parses export_presets.cfg, project.godot and .github/workflows/ios.yml.
Does not invoke Godot, xcodebuild, GitHub Actions or any network API.
"""
from pathlib import Path
import re
import sys
import yaml

ROOT = Path(__file__).resolve().parents[3]
NORMAL_BUNDLE = "com.lwhh1.dsws"
EASY_BUNDLE = "com.lwhh1.dsws.easy"
EASY_DISPLAY_NAME = "DSWS-Easy"

passed = 0
failed = 0


def check(name, ok, extra=""):
    global passed, failed
    if ok:
        passed += 1
        print(f"PASS {name} {extra}".rstrip())
    else:
        failed += 1
        print(f"FAIL {name} {extra}".rstrip())


def main():
    export_text = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
    project_text = (ROOT / "project.godot").read_text(encoding="utf-8")
    workflow_path = ROOT / ".github" / "workflows" / "ios.yml"
    workflow_text = workflow_path.read_text(encoding="utf-8")
    workflow_files = sorted(p.name for p in (ROOT / ".github" / "workflows").glob("*.yml"))

    # export_presets.cfg: iOS preset fields
    ios_section = export_text.split("[preset.1]", 1)[1]
    bundle = re.search(r'^application/bundle_identifier="([^"]*)"', ios_section, re.M)
    short_version = re.search(r'^application/short_version="([^"]*)"', ios_section, re.M)
    build_version = re.search(r'^application/version="([^"]*)"', ios_section, re.M)
    plist = re.search(r'^application/additional_plist_content="([^"]*)"', ios_section, re.M)
    check("iOS preset exists", "name=\"iOS\"" in ios_section)
    check("iOS bundle identifier is easy suffix", bundle is not None and bundle.group(1) == EASY_BUNDLE and bundle.group(1) != NORMAL_BUNDLE, bundle.group(1) if bundle else "missing")
    check("iOS short version is numeric dotted", short_version is not None and re.fullmatch(r"\d+(\.\d+){1,2}", short_version.group(1)) is not None, short_version.group(1) if short_version else "missing")
    check("iOS build number distinct from normal 142", build_version is not None and build_version.group(1).isdigit() and build_version.group(1) != "142", build_version.group(1) if build_version else "missing")
    plist_text = plist.group(1) if plist else ""
    name_m = re.search(r"<key>CFBundleName</key><string>([^<]+)</string>", plist_text)
    display_m = re.search(r"<key>CFBundleDisplayName</key><string>([^<]+)</string>", plist_text)
    check("easy display name constant is valid ASCII appIdName identifier", EASY_DISPLAY_NAME.isascii() and re.fullmatch(r"[A-Za-z0-9.-]+", EASY_DISPLAY_NAME) is not None, EASY_DISPLAY_NAME)
    check("CFBundleName is ASCII DSWS-Easy (valid SideStore appIdName)", name_m is not None and name_m.group(1) == EASY_DISPLAY_NAME and name_m.group(1).isascii() and re.fullmatch(r"[A-Za-z0-9.-]+", name_m.group(1)) is not None, name_m.group(1) if name_m else "missing")
    check("CFBundleDisplayName is ASCII DSWS-Easy (distinct from normal DSWS)", display_m is not None and display_m.group(1) == EASY_DISPLAY_NAME and display_m.group(1) != "DSWS" and display_m.group(1).isascii() and re.fullmatch(r"[A-Za-z0-9.-]+", display_m.group(1)) is not None, display_m.group(1) if display_m else "missing")
    check("iOS additional plist content contains no non-ASCII app name", plist_text.isascii() and "斗神" not in plist_text, "non-ascii" if not plist_text.isascii() else "")
    check("Android preset untouched", 'package/unique_name="com.drh.dsxy.offline"' in export_text)

    # project.godot: keep engine/project name DSWS for xcode scheme, isolate user dir
    project_name_m = re.search(r'^config/name="([^"]*)"', project_text, re.M)
    check("project.godot keeps config/name DSWS for xcode scheme", project_name_m is not None and project_name_m.group(1) == "DSWS" and project_name_m.group(1).isascii(), project_name_m.group(1) if project_name_m else "missing")
    check("iOS preset name is ASCII", re.search(r'^name="([^"]*)"', ios_section, re.M) is not None and re.search(r'^name="([^"]*)"', ios_section, re.M).group(1).isascii(), re.search(r'^name="([^"]*)"', ios_section, re.M).group(1) if re.search(r'^name="([^"]*)"', ios_section, re.M) else "missing")
    check("project.godot custom user dir is easy-isolated", 'config/custom_user_dir_name="DSXYOfflineEasy"' in project_text and 'config/custom_user_dir_name="DSXYOffline"' not in project_text)

    # workflow: same single workflow, manual dispatch for branch, no auto-trigger on easy branch
    check("single iOS workflow reused", workflow_files == ["ios.yml"], str(workflow_files))
    data = yaml.safe_load(workflow_text)
    on_block = data.get("on", data.get(True))
    check("workflow YAML parses and has workflow_dispatch", isinstance(data, dict) and isinstance(on_block, dict) and "workflow_dispatch" in on_block)
    push = on_block.get("push", {}) if isinstance(on_block, dict) else {}
    push_branches = push.get("branches", []) if isinstance(push, dict) else []
    check("push trigger stays main only (no auto Actions on easy push)", push_branches == ["main"], str(push_branches))
    env = data.get("env", {}) if isinstance(data, dict) else {}
    check("workflow build label marks easy version", "低难度版本" in str(env.get("BUILD_LABEL", "")) and "元宝入口" in str(env.get("BUILD_LABEL", "")) and "经验20倍" in str(env.get("BUILD_LABEL", "")), str(env.get("BUILD_LABEL", "")))
    check("workflow release tag prefix isolated from normal ios-", str(env.get("RELEASE_TAG_PREFIX", "")) == "ios-easy")
    check("workflow asset prefix isolated from normal DSWS-", str(env.get("ASSET_PREFIX", "")) == "DSWS-easy")
    check("workflow IPA file name marks easy", str(env.get("IPA_NAME", "")) == "DSWS-easy-unsigned.ipa")
    check("publish tag/asset use easy prefixes", 'TAG="${RELEASE_TAG_PREFIX}-$GITHUB_RUN_NUMBER-$SHORT_SHA"' in workflow_text and 'ASSET="${ASSET_PREFIX}-$SHORT_SHA-r$GITHUB_RUN_NUMBER.ipa"' in workflow_text)
    check("release title marks easy label", '--title "${BUILD_LABEL} · iOS build #$GITHUB_RUN_NUMBER ($SHORT_SHA)"' in workflow_text)
    check("release notes include coexistence identity, ASCII display name and unlimited yuanbao", "Bundle ID: com.lwhh1.dsws.easy" in workflow_text and "显示名: DSWS-Easy" in workflow_text and "不覆盖正常版" in workflow_text and "不限次数免费领取" in workflow_text and "每次+100" in workflow_text and "显示名: 斗神" not in workflow_text, "missing notes fragment" if not ("不限次数免费领取" in workflow_text and "每次+100" in workflow_text) else "")
    check("failure artifact name marks easy", "name: ios-easy-logs-${{ github.run_id }}" in workflow_text)
    check("same workflow keeps Godot export and scheme DSWS", '--export-release "iOS"' in workflow_text and "-scheme DSWS" in workflow_text)

    print(f"EASY_IOS_CONFIG passed={passed} failed={failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())