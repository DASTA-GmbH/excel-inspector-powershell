"""Read-only, fail-closed checks for an initial Gallery submission."""
import json
import os
from pathlib import Path
import re
from urllib.request import Request, urlopen, HTTPRedirectHandler, build_opener
from urllib.error import HTTPError
from xml.etree import ElementTree

REPO = "DASTA-GmbH/excel-inspector-powershell"
API = "https://api.github.com/repos/" + REPO
MODULE = "DastaExcelInspector"
GALLERY = "https://www.powershellgallery.com"
CATALOG = GALLERY + "/api/v2/FindPackagesById()?id='DastaExcelInspector'"
GUIDES = ["https://www.dasta-gmbh.de/" + path + "/excel-inspector/"
          for path in ("wissen", "en/insights")]


def require(condition, message):
    if not condition:
        raise SystemExit(message)


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def fetch(url, expected=200):
    req = Request(url, headers={"User-Agent": "DASTA-Gallery-preflight"})
    opener = urlopen
    if url.startswith(API + "/commits/"):
        req.add_unredirected_header("Authorization", "Bearer " + os.environ["GH_TOKEN"])
        opener = build_opener(NoRedirect()).open
    try:
        with opener(req, timeout=25) as response:
            require(response.status == expected, "Unexpected response for " + url)
            require(response.url == url or url.startswith("https://github.com/" + REPO + "/releases/download/"),
                    "Unexpected redirect for " + url)
            body = response.read(4000001)
            require(len(body) <= 4000000, "Response too large")
            return body
    except HTTPError as exc:
        if expected == exc.code == 404 and exc.url == url:
            return b""
        raise


def check(env, get, dist):
    sha = env["GITHUB_SHA"]
    version = env["VERSION"]
    require(env["GITHUB_REPOSITORY"] == REPO and env["GITHUB_REF"] == "refs/heads/main", "Wrong source")
    require(env["GITHUB_EVENT_NAME"] == "workflow_dispatch" and env["GITHUB_RUN_ATTEMPT"] == "1",
            "Use a fresh manual run")
    require(re.fullmatch("[0-9a-f]{40}", sha) and env["APPROVED_SHA"] == sha, "Commit not approved")
    require(version == "0.1.0" and env["CONFIRM"] == MODULE + " " + version, "Invalid release confirmation")
    tag = "v" + version
    for ref in ("heads/main", "tags/" + tag):
        commit = json.loads(get(API + "/commits/" + ref))
        require(commit["sha"] == sha, "Branch or tag changed")
    asset = MODULE + "-" + version + ".zip"
    target = "https://github.com/" + REPO + "/releases/download/" + tag + "/" + asset
    require(get(target) == (dist / asset).read_bytes(), "Published GitHub ZIP differs from build")
    for page in GUIDES:
        content = get(page)
        require(b'id="powershell"' in content and b'Test-DastaExcelExport' in content and
                REPO.encode() in content, "Missing published guide: " + page)
    root = ElementTree.fromstring(get(CATALOG))
    require(root.tag == "{http://www.w3.org/2005/Atom}feed", "Unexpected Gallery feed")
    require(not root.findall("{*}entry"), "Package name already present, check owner and prior runs")
    for suffix in ["", "/" + version]:
        get(GALLERY + "/packages/" + MODULE + suffix, 404)
    print("Release, website and Gallery checks passed")


if __name__ == "__main__":
    check(os.environ, fetch, Path("out"))
