#!/bin/bash
# Build Rhythm 1.4.1 — native RootHide deb (iphoneos-arm64e, no var/jb prefix).
# Runs on a macOS GitHub Actions runner. Produces
# Rhythm_1.4.1_iphoneos-arm64e.deb in the repository root.
# No Homebrew / dpkg dependency: the .deb is assembled with python3 stdlib
# (ar + tarfile), and signing uses a prebuilt ldid download with a
# codesign ad-hoc fallback.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$(pwd)"
SRC="$ROOT/rhythm"
OUT="$ROOT/Rhythm_1.4.1_iphoneos-arm64e.deb"

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "SDK: $SDK"
xcodebuild -version

WORK="$(mktemp -d)"
PKG="$WORK/package"
mkdir -p "$PKG/DEBIAN" \
  "$PKG/Library/MobileSubstrate/DynamicLibraries" \
  "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle" \
  "$PKG/Library/PreferenceLoader/Preferences"

CFLAGS="-arch arm64 -arch arm64e -isysroot $SDK -miphoneos-version-min=15.0 -fobjc-arc -O2 -Wall"

# 1) Tweak dylib (injected into SpringBoard only)
# shellcheck disable=SC2086
clang $CFLAGS -dynamiclib -install_name @rpath/Rhythm.dylib \
  -framework UIKit -framework Foundation -framework QuartzCore -framework CoreGraphics -framework CoreTelephony \
  "$SRC/Rhythm/Rhythm.m" \
  -o "$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.dylib"
cp "$SRC/Rhythm/Rhythm.plist" "$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.plist"

# 2) Preference bundle. RhythmPrefsController is a PSListController
#    subclass (v1.0.3): 1.0.3's plain UIViewController crashed on entry,
#    most likely from framework-only messages (setSpecifier: etc.), while
#    1.0.0/1.0.1's specifiers/Root.plist route rendered blank. So the
#    controller answers framework messages, -specifiers returns a stored
#    empty array (Root.plist never loaded; still copied as a fallback
#    reference), and the code-drawn UI runs on the controller's table.
#    Link the private Preferences framework when the SDK ships it
#    (verified present in 1.0.1's build); otherwise RhythmPrefs.m
#    registers the same subclass dynamically at load time.
PREF_FW_DIR="$SDK/System/Library/PrivateFrameworks/Preferences.framework"
echo "Preferences private framework check: $PREF_FW_DIR"
if [ -e "$PREF_FW_DIR/Preferences.tbd" ] || [ -e "$PREF_FW_DIR/Preferences" ]; then
  echo "Preferences framework found in SDK:"
  ls "$PREF_FW_DIR"
  PREF_CFLAGS="-DRH_LINK_PREFERENCES=1 -F$SDK/System/Library/PrivateFrameworks"
  PREF_LIBS="-framework Preferences"
else
  echo "Preferences framework NOT in SDK; using dynamic-registration fallback."
  PREF_CFLAGS="-DRH_LINK_PREFERENCES=0"
  PREF_LIBS=""
fi
# shellcheck disable=SC2086
clang $CFLAGS $PREF_CFLAGS -bundle \
  -framework UIKit -framework Foundation -framework CoreGraphics $PREF_LIBS \
  "$SRC/RhythmPrefs/RhythmPrefs.m" \
  -o "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/RhythmPrefs"
echo "Preference bundle linked libraries:"
otool -L "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/RhythmPrefs" || true
cp "$SRC/RhythmPrefs/Info.plist" "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/Info.plist"
cp "$SRC/RhythmPrefs/Root.plist" "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/Root.plist"
cp "$SRC/RhythmPrefsEntry.plist" "$PKG/Library/PreferenceLoader/Preferences/RhythmPrefs.plist"

# 3) Icons generated with python3 stdlib (no binary files in the repo)
python3 - "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle" <<'PYEOF'
import struct, sys, zlib, math, os
outdir = sys.argv[1]
def png(path, size):
    rows = []
    bars = [0.45, 0.8, 1.0, 0.65, 0.9, 0.55, 0.75]
    n = len(bars)
    for y in range(size):
        row = bytearray(b'\x00')
        for x in range(size):
            # rounded-rect background, dark indigo
            r = size * 0.22
            cx = min(max(x, r), size - r); cy = min(max(y, r), size - r)
            inside = (x - cx) ** 2 + (y - cy) ** 2 <= r * r
            if not inside:
                row += bytes((0, 0, 0, 0)); continue
            px = (26, 22, 54, 255)
            slot = size / (n + 1)
            i = int(x / slot) - 0
            idx = min(max(int((x - slot * 0.5) / slot), 0), n - 1)
            bx = slot * (idx + 1)
            bw = slot * 0.42
            bh = bars[idx] * size * 0.62
            if abs(x - bx) < bw / 2 and size * 0.82 - bh < y < size * 0.82:
                t = idx / (n - 1)
                px = (int(0 + 255 * t), int(200 - 155 * t), int(255 - 106 * t), 255)
            row += bytes(px)
        rows.append(bytes(row))
    raw = b''.join(rows)
    def chunk(tag, data):
        c = struct.pack('>I', len(data)) + tag + data
        return c + struct.pack('>I', zlib.crc32(tag + data) & 0xffffffff)
    data = (b'\x89PNG\r\n\x1a\n'
            + chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(raw))
            + chunk(b'IEND', b''))
    with open(path, 'wb') as f:
        f.write(data)
png(os.path.join(outdir, 'icon.png'), 29)
png(os.path.join(outdir, 'icon@2x.png'), 58)
png(os.path.join(outdir, 'icon@3x.png'), 87)
print('icons generated')
PYEOF

# 4) Sign (ad-hoc signature jailbreak loaders expect).
#    Preference order: ldid already on PATH -> prebuilt ldid binary from the
#    ProcursusTeam/ldid GitHub release (macOS, matching runner arch) ->
#    codesign ad-hoc fallback. Never installs anything via Homebrew.
DYLIB="$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.dylib"
PREFBIN="$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/RhythmPrefs"

LDID=""
if command -v ldid >/dev/null 2>&1; then
  LDID="$(command -v ldid)"
  echo "ldid found on PATH: $LDID"
else
  case "$(uname -m)" in
    arm64)  LDID_ASSET="ldid_macosx_arm64" ;;
    x86_64) LDID_ASSET="ldid_macosx_x86_64" ;;
    *)      LDID_ASSET="" ;;
  esac
  if [ -n "$LDID_ASSET" ]; then
    # Direct release-asset URLs first: the GitHub API is rate-limited on
    # shared runner IPs, which is likely why v1.0.0 fell back to codesign.
    for LDID_TAG in v2.1.5-procursus7 v2.1.5-procursus6 v2.1.5-procursus5; do
      LDID_DIRECT="https://github.com/ProcursusTeam/ldid/releases/download/$LDID_TAG/$LDID_ASSET"
      echo "Trying prebuilt ldid: $LDID_DIRECT"
      if curl -fsSL --retry 2 --max-time 60 -o "$WORK/ldid" "$LDID_DIRECT"; then
        chmod +x "$WORK/ldid"
        xattr -c "$WORK/ldid" >/dev/null 2>&1 || true
        if file "$WORK/ldid" | grep -q "Mach-O"; then
          LDID="$WORK/ldid"
          echo "Downloaded ldid: $LDID_DIRECT"
          file "$LDID"
          break
        fi
        echo "Downloaded file is not a Mach-O binary, trying next tag:"
        file "$WORK/ldid" || true
      fi
    done
  fi
  if [ -z "$LDID" ] && [ -n "$LDID_ASSET" ]; then
    echo "Direct ldid download failed; trying GitHub API for latest release..."
    LDID_URL="$(curl -fsSL --max-time 30 \
      https://api.github.com/repos/ProcursusTeam/ldid/releases/latest \
      | LDID_ASSET="$LDID_ASSET" python3 -c '
import json, os, sys
try:
    rel = json.load(sys.stdin)
    for a in rel.get("assets", []):
        if a.get("name") == os.environ["LDID_ASSET"]:
            print(a["browser_download_url"])
            break
except Exception:
    pass
' || true)"
    if [ -n "$LDID_URL" ] && curl -fsSL --max-time 60 -o "$WORK/ldid" "$LDID_URL"; then
      chmod +x "$WORK/ldid"
      xattr -c "$WORK/ldid" >/dev/null 2>&1 || true
      if file "$WORK/ldid" | grep -q "Mach-O"; then
        LDID="$WORK/ldid"
        echo "Downloaded ldid: $LDID_URL"
        file "$LDID"
      else
        echo "Downloaded ldid is not a Mach-O binary, ignoring it:"
        file "$WORK/ldid" || true
      fi
    else
      echo "Could not download prebuilt ldid; will fall back to codesign."
    fi
  fi
fi

SIGN_METHOD=""
if [ -n "$LDID" ]; then
  if "$LDID" -S "$DYLIB" && "$LDID" -S "$PREFBIN"; then
    SIGN_METHOD="ldid ($LDID)"
  else
    echo "ldid signing failed; falling back to codesign ad-hoc."
  fi
fi
if [ -z "$SIGN_METHOD" ]; then
  codesign -f -s - "$DYLIB"
  codesign -f -s - "$PREFBIN"
  SIGN_METHOD="codesign ad-hoc (fallback, no ldid)"
fi
echo "Signing method used: $SIGN_METHOD"

echo "=== architectures ==="
file "$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.dylib"
lipo -info "$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.dylib"
file "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/RhythmPrefs"
lipo -info "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/RhythmPrefs"

# 5) DEBIAN control + scripts (RootHide: iphoneos-arm64e, /bin/sh shebang)
cat > "$PKG/DEBIAN/control" <<'EOF'
Package: com.suifeng.rhythm
Name: Rhythm 律动
Version: 1.4.1
Architecture: iphoneos-arm64e
Description: 独立音乐律动插件：播放音乐时在屏幕上显示律动动画。设置 → Rhythm 律动，可调任意位置（百分比滑杆/主屏幕直接拖动，触摸穿透不挡操作）、大小（宽/高/条数）、颜色（跟随封面/彩虹渐变/预设/自定义RGB/渐变双色）、种类（条形/波浪/圆点/环形/线条/块状/胶囊），以及不透明度、灵敏度、镜像、暂停显示与显示范围。颜色自适应背景（默认开）：自动与背景拉开对比并加描边，避免同色看不见。Duo 星环（默认开，设置里单独子页面调试，可关闭）：电池星环替换原生信号/Wi-Fi/电池/网络标识，环弧为电量、环内百分比与 Wi-Fi/5GA、双排圆点为双卡信号，大小/百分比/位置可调，关闭恢复原生。真实音频：检测到 Mitsuha 6 音频服务（libmitsuha6/AudioSnapshotServer2，Chariz 源安装）时律动跟真实音乐走，未检测到自动用更真实的模拟频谱兜底。RootHide 原生包，无需转换。
Maintainer: suifeng
Author: suifeng
Section: Tweaks
Depends: mobilesubstrate (>= 0.9.5000), preferenceloader
Recommends: com.ryannair05.libmitsuha6, com.ryannair05.audiosnapshotserver2
EOF

cat > "$PKG/DEBIAN/postinst" <<'EOF'
#!/bin/sh
# Refresh Settings so the Rhythm entry appears; user resprings to load tweak.
killall -9 Preferences >/dev/null 2>&1 || true
exit 0
EOF

cat > "$PKG/DEBIAN/prerm" <<'EOF'
#!/bin/sh
killall -9 Preferences >/dev/null 2>&1 || true
exit 0
EOF

chmod 0755 "$PKG/DEBIAN/postinst" "$PKG/DEBIAN/prerm"
chmod 0755 "$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.dylib"
chmod 0755 "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/RhythmPrefs"

# 6) Package with python3 stdlib only (ar archive of debian-binary,
#    control.tar.gz, data.tar.gz). No dpkg-deb, no Homebrew.
rm -f "$OUT"
python3 - "$PKG" "$OUT" <<'PYEOF'
import gzip, io, os, stat, sys, tarfile

pkg, out = sys.argv[1], sys.argv[2]

def add_tree(tf, root, skip_top=()):
    """Add root's contents to tf as ./-prefixed entries, dirs first,
    root-owned, modes taken from the filesystem."""
    def add_dir(arcname):
        ti = tarfile.TarInfo(arcname)
        ti.type = tarfile.DIRTYPE
        ti.mode = 0o755
        ti.mtime = 0
        ti.uid = ti.gid = 0
        ti.uname = ti.gname = "root"
        tf.addfile(ti)
    add_dir("./")
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames.sort()
        rel = os.path.relpath(dirpath, root)
        if rel == ".":
            dirnames[:] = [d for d in dirnames if d not in skip_top]
        else:
            add_dir("./" + rel.replace(os.sep, "/") + "/")
        for name in sorted(filenames):
            if rel == "." and name in skip_top:
                continue
            full = os.path.join(dirpath, name)
            arc = "./" + os.path.relpath(full, root).replace(os.sep, "/")
            st = os.stat(full)
            ti = tarfile.TarInfo(arc)
            ti.size = st.st_size
            ti.mode = stat.S_IMODE(st.st_mode)
            ti.mtime = 0
            ti.uid = ti.gid = 0
            ti.uname = ti.gname = "root"
            with open(full, "rb") as f:
                tf.addfile(ti, f)

def make_targz(root, skip_top=()):
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode="w", format=tarfile.GNU_FORMAT) as tf:
        add_tree(tf, root, skip_top)
    buf = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", fileobj=buf,
                       compresslevel=9, mtime=0) as gz:
        gz.write(raw.getvalue())
    return buf.getvalue()

control_tgz = make_targz(os.path.join(pkg, "DEBIAN"))
data_tgz = make_targz(pkg, skip_top=("DEBIAN",))

def ar_member(name, data):
    header = ("%-16s%-12d%-6d%-6d%-8o%-10d`\n"
              % (name + "/", 0, 0, 0, 0o100644, len(data))).encode()
    assert len(header) == 60, len(header)
    pad = b"\n" if len(data) % 2 else b""
    return header + data + pad

with open(out, "wb") as f:
    f.write(b"!<arch>\n")
    f.write(ar_member("debian-binary", b"2.0\n"))
    f.write(ar_member("control.tar.gz", control_tgz))
    f.write(ar_member("data.tar.gz", data_tgz))
print("deb written:", out)
PYEOF

echo "=== deb info (control) ==="
cat "$PKG/DEBIAN/control"
echo "=== deb contents (data.tar.gz) ==="
python3 - "$OUT" <<'PYEOF'
import io, sys, tarfile
data = open(sys.argv[1], "rb").read()
assert data[:8] == b"!<arch>\n", "not an ar archive"
off = 8
members = {}
while off + 60 <= len(data):
    hdr = data[off:off + 60]
    name = hdr[0:16].decode().strip().rstrip("/")
    size = int(hdr[48:58].decode().strip())
    members[name] = data[off + 60:off + 60 + size]
    print("ar member: %-16s %d bytes" % (name, size))
    off += 60 + size + (size % 2)
assert members["debian-binary"] == b"2.0\n"
for label in ("control.tar.gz", "data.tar.gz"):
    print("--- %s ---" % label)
    with tarfile.open(fileobj=io.BytesIO(members[label]), mode="r:gz") as tf:
        for m in tf.getmembers():
            print("%s %5d  %s" % (oct(m.mode), m.size, m.name))
PYEOF
ls -lh "$OUT"
