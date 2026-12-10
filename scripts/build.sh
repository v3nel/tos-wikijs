#!/usr/bin/env bash
# Build the two TOS 7 Docker packages (x86_64 and aarch64) and run the
# official TOSAppSelfTestingTool check. The archive layout is guide chapter 9.2:
# exactly config.ini, <id>.lang, <id>.svg and docker-compose.yml.
# Everything app-specific is read from image-lock.json and package/.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT}"

TOOL_VERSION="v1.0.3-beta"
TOOL_NAME="TOSAppSelfTestingTool_amd64"
TOOL_URL="https://github.com/terramaster-tos/tos-app-pkg-tools/releases/download/${TOOL_VERSION}/${TOOL_NAME}"
TOOL_SHA="7d4fdc3ad5515322d1b947f344c293d66df6063a6047b1dbd57d5bdecad11234"
TOOL_PATH="${ROOT}/tools/${TOOL_NAME}"

mkdir -p "${ROOT}/tools" "${ROOT}/dist" "${ROOT}/reports"

if [[ ! -x "${TOOL_PATH}" ]]; then
  echo "Downloading ${TOOL_NAME} ${TOOL_VERSION}"
  curl -fsSL -o "${TOOL_PATH}" "${TOOL_URL}"
  chmod 755 "${TOOL_PATH}"
fi
echo "${TOOL_SHA}  ${TOOL_PATH}" | sha256sum -c -

python3 - "${ROOT}" << 'PY'
import gzip, hashlib, json, pathlib, sys, tarfile, xml.etree.ElementTree as ET

root = pathlib.Path(sys.argv[1])
lock = json.loads((root / "image-lock.json").read_text(encoding="utf-8"))
app_id = lock["app_id"]
has_ui = lock["ui"]
license_id = lock["license"]
support = lock["support_url"]
publisher = "Venel"

lang = (root / "package/common" / f"{app_id}.lang").read_bytes()
svg = (root / "package/common" / f"{app_id}.svg").read_bytes()
config_tmpl = (root / "package/templates/config.ini.in").read_text(encoding="utf-8")
compose_tmpl = (root / "package/templates/docker-compose.yml.in").read_text(encoding="utf-8")

required_langs = [
    "zh-cn", "zh-hk", "en-us", "ko-kr", "ja-jp", "de-de", "fr-fr", "it-it",
    "es-es", "hu-hu", "pl-pl", "tr-tr", "ru-ru", "pt-pt", "cs-cz", "da-dk",
    "nl-nl", "nb-no", "sv-se", "el-gr", "ro-ro", "th-th", "vi-vn", "id-id",
    "ar-sa", "he-il",
]
if lang.startswith(b"\xef\xbb\xbf"):
    raise SystemExit("lang file has a UTF-8 BOM")
if b"\r" in lang or b"\r" in svg:
    raise SystemExit("CRLF found in lang or svg")
section, fields = None, {}
for raw in lang.decode("utf-8").split("\n"):
    line = raw.strip()
    if not line:
        continue
    if line.startswith("[") and line.endswith("]"):
        section = line[1:-1]
        fields[section] = {}
        continue
    key, _, value = line.partition("=")
    value = value.strip()
    if len(value) >= 2 and value[0] == '"' and value[-1] == '"':
        value = value[1:-1]
    fields[section][key.strip()] = value
missing = [t for t in required_langs if t not in fields]
if missing:
    raise SystemExit(f"missing languages: {missing}")
for tag, body in fields.items():
    for key in ("name", "auth", "descript"):
        if not body.get(key, "").strip():
            raise SystemExit(f"{tag} {key} is empty")
    if license_id not in body["descript"]:
        raise SystemExit(f"{tag} descript does not declare {license_id}")
    if support not in body["descript"]:
        raise SystemExit(f"{tag} descript has no support link")
    if body["auth"] != publisher:
        raise SystemExit(f"{tag} auth must be {publisher}")

if svg.startswith(b"\xef\xbb\xbf"):
    raise SystemExit("svg has a BOM")
if len(svg) > 50 * 1024:
    raise SystemExit("svg is over 50 KiB")
root_xml = ET.fromstring(svg)
if root_xml.get("viewBox") != "0 0 512 512":
    raise SystemExit(f"unexpected viewBox {root_xml.get('viewBox')}")
forbidden_tags = {"script", "foreignobject", "iframe", "object", "embed", "image"}
count = 0
for el in root_xml.iter():
    count += 1
    local = el.tag.rsplit("}", 1)[-1].lower()
    if local in forbidden_tags:
        raise SystemExit(f"forbidden svg tag {local}")
    for attr in el.attrib:
        if attr.rsplit("}", 1)[-1].lower().startswith("on"):
            raise SystemExit(f"forbidden svg attribute {attr}")
if count > 50:
    raise SystemExit(f"svg has {count} start tags, limit is 50")

reserved_ports = {22, 80, 443, 445, 3306, 5050, 5432, 6379, 8181, 8443}
host_ports = lock["host_ports"]
for p in host_ports:
    if p in reserved_ports:
        raise SystemExit(f"host port {p} is reserved")

repo, tag = lock["repository"], lock["tag"]
member_names = ["config.ini", f"{app_id}.lang", f"{app_id}.svg", "docker-compose.yml"]
for platform, info in lock["platforms"].items():
    digest = info["manifest_digest"]
    if not digest.startswith("sha256:") or len(digest) != 7 + 64:
        raise SystemExit(f"bad digest for {platform}")
    image_ref = f"{repo}:{tag}@{digest}"

    config = config_tmpl.replace("@PLATFORM@", platform)
    if "@" in config:
        raise SystemExit("unsubstituted token in config.ini")
    parsed = json.loads(config)
    required = ["id", "icon", "publisher", "exec", "version", "help", "category",
                "platform", "application_type", "user", "depend", "compose_project"]
    if has_ui:
        required += ["open_path", "path"]
    for key in required:
        if parsed.get(key) in (None, "", [], {}):
            raise SystemExit(f"{platform} config missing {key}")
    if parsed["id"] != app_id or parsed["platform"] != platform or parsed["application_type"] != "docker":
        raise SystemExit("config id, platform or type mismatch")
    if parsed["id"].startswith("tos") or parsed["user"] == "root":
        raise SystemExit("illegal id or user")
    if "type" in parsed:
        raise SystemExit("type and open_path must not coexist")
    if len(parsed["category"]) > 3:
        raise SystemExit("more than 3 categories")
    if has_ui and (parsed["open_path"] is not True or not parsed["path"].startswith("http://${ip}:")):
        raise SystemExit("docker UI must use open_path and ${ip}")
    if not has_ui and (parsed.get("path") or parsed.get("open_path")):
        raise SystemExit("no-UI app must not set path or open_path")
    if "DockerEngine" not in parsed["depend"]:
        raise SystemExit("depend must include DockerEngine")
    if parsed["publisher"] != publisher:
        raise SystemExit(f"publisher must be {publisher}")
    if parsed["version"] != lock["version"]:
        raise SystemExit("config version differs from image-lock version")
    for reserved in ("host_network", "container_runtime", "sandbox", "auto_update",
                     "upstream_url", "license", "min_memory", "min_cpu", "min_disk"):
        if reserved in parsed:
            raise SystemExit(f"reserved config field {reserved}")

    compose = compose_tmpl.replace("@IMAGE_REF@", image_ref)
    for extra in lock.get("extra_images", []):
        e_digest = extra["platforms"][platform]["manifest_digest"]
        if not e_digest.startswith("sha256:") or len(e_digest) != 7 + 64:
            raise SystemExit(f"bad extra image digest for {platform}")
        compose = compose.replace(extra["token"], f'{extra["repository"]}:{extra["tag"]}@{e_digest}')
    if "@IMAGE_REF@" in compose or "_IMAGE_REF@" in compose:
        raise SystemExit("image ref was not substituted")
    lowered = compose.lower()
    for banned in ("privileged", "network_mode", "docker.sock", "ghcr.io", "quay.io",
                   ":latest", "cap_add", "/volume*"):
        if banned in lowered:
            raise SystemExit(f"{platform} compose contains {banned}")
    if "TZ=" in compose or "Asia/Shanghai" in compose:
        raise SystemExit("compose must not set a default timezone")
    if f'user: "{lock["user"]}"' not in compose:
        raise SystemExit("compose user does not match image-lock")
    if lock["user"].split(":")[0] == "0":
        raise SystemExit("compose user is root")
    if lock.get("healthcheck", True) and "healthcheck:" not in compose:
        raise SystemExit("compose has no healthcheck")
    if has_ui and "x-app-meta:" not in compose:
        raise SystemExit("UI app needs x-app-meta")
    # Comments must not sit inside the volumes or ports sequences (guide 9.3 rule 3).
    in_seq, key_indent = None, 0
    for line in compose.splitlines():
        stripped = line.strip()
        indent = len(line) - len(line.lstrip(" "))
        if stripped in ("volumes:", "ports:"):
            in_seq, key_indent = stripped[:-1], indent
            continue
        if in_seq:
            if stripped and indent <= key_indent:
                in_seq = None
            elif stripped.startswith("#"):
                raise SystemExit(f"comment inside {in_seq} sequence")
            elif " #" in stripped:
                raise SystemExit(f"inline comment inside {in_seq} sequence")

    out_dir = root / "package" / platform
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "config.ini").write_text(config, encoding="utf-8", newline="\n")
    (out_dir / f"{app_id}.lang").write_bytes(lang if lang.endswith(b"\n") else lang + b"\n")
    (out_dir / f"{app_id}.svg").write_bytes(svg if svg.endswith(b"\n") else svg + b"\n")
    (out_dir / "docker-compose.yml").write_text(compose, encoding="utf-8", newline="\n")
    for name in member_names:
        if b"\r" in (out_dir / name).read_bytes():
            raise SystemExit(f"CRLF in {platform}/{name}")

    archive = root / "dist" / f"{app_id}_{platform}.tar.gz"
    # Reproducible archive: fixed gzip header time, fixed owner and mtime.
    with open(archive, "wb") as raw, gzip.GzipFile(filename="", mode="wb", fileobj=raw, mtime=0) as gz, \
            tarfile.open(fileobj=gz, mode="w", format=tarfile.GNU_FORMAT) as tar:
        for name in member_names:
            ti = tar.gettarinfo(str(out_dir / name), arcname=name)
            ti.uid = ti.gid = 0
            ti.uname = ti.gname = "root"
            ti.mtime = 0
            with open(out_dir / name, "rb") as fh:
                tar.addfile(ti, fh)
    sha = hashlib.sha256(archive.read_bytes()).hexdigest()
    (root / "dist" / f"{app_id}_{platform}.tar.gz.sha256").write_text(
        f"{sha}  {archive.name}\n", encoding="utf-8")
    with tarfile.open(archive, "r:gz") as tar:
        if tar.getnames() != member_names:
            raise SystemExit(f"unexpected archive members: {tar.getnames()}")
    print(f"built {archive.name} sha256={sha}")
print("static checks passed")
PY

APP_ID="$(python3 -c "import json;print(json.load(open('${ROOT}/image-lock.json'))['app_id'])")"
(
  cd "${ROOT}"
  sha256sum "dist/${APP_ID}_x86_64.tar.gz" "dist/${APP_ID}_aarch64.tar.gz" > SHA256SUMS
)
echo "wrote ${ROOT}/SHA256SUMS"

fail=0
for platform in x86_64 aarch64; do
  pkg="${ROOT}/dist/${APP_ID}_${platform}.tar.gz"
  echo "---- TOSAppSelfTestingTool -c ${pkg}"
  "${TOOL_PATH}" -c "${pkg}" -o "${ROOT}/reports" || fail=1
  echo "---- TOSAppSelfTestingTool -c package/${platform}"
  "${TOOL_PATH}" -c "${ROOT}/package/${platform}" || fail=1
done

mkdir -p "${ROOT}/dist/self-test"
if compgen -G "${ROOT}/reports/*.md" > /dev/null; then
  cp -f "${ROOT}/reports/"*.md "${ROOT}/dist/self-test/"
fi

if [[ "${fail}" -ne 0 ]]; then
  echo "official self-test reported a blocking issue" >&2
  exit 1
fi
echo "official self-test passed for both architectures"
