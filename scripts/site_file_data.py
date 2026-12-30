"""The site's page of what a file may hold and what is left out, /file-data/, and its data file,
/file-data.json.

One source: docs/file-data.json, which the package's FileDataDocumentTests hold to the code (the
documented policies of photos and videos). The page's lists are built from that file and the data
file is that file, byte for byte, so neither can say something the app doesn't do. The switches'
names are read from the app's own titles (PrivacySettingsView.title(of:)).

Standard library only. Loaded by scripts/build-site.py and scripts/site_checks.py.
"""
import html
import json
import re

SOURCE = "docs/file-data.json"
CONTENT = "site/content/file-data.json"
TITLES = "App/NopeUI/PrivacySettingsView.swift"
PAGE = "/file-data/"
DATA = "/file-data.json"
# How the page names a TIFF directory and a photo format of the data file.
DIRECTORIES = {
    "primary": "TIFF", "exif": "Exif", "gps": "GPS", "interoperability": "Interoperability",
    "subImage": "Preview", "followingImage": "Following image",
}
FORMATS = {"raw": "DNG", "heif": "HEIF", "jpeg": "JPEG"}
TITLE = re.compile(r'case \.(\w+): LocalizedStringResource\("((?:[^"\\]|\\.)*)"')


class FileDataError(Exception):
    """A reason the page can't be built."""


def switch_titles(swift):
    """Each switch of Details in Each File with its title in the app, in the app's order."""
    start = swift.find("static func title(of item: MetadataItem)")
    end = swift.find("\n    }\n", start)
    titles = dict(TITLE.findall(swift[start:end])) if start >= 0 else {}
    if not titles:
        raise FileDataError(f"{TITLES}: the switches' titles can't be read")
    return titles


def load(root):
    """The data file as bytes and as data, and the switches' titles."""
    raw = (root / SOURCE).read_bytes()
    return raw, json.loads(raw), switch_titles((root / TITLES).read_text(encoding="utf-8"))


def photo_item(entry):
    """One photo tag: its name, then where it is and, unless every format has it, which formats."""
    where = f"{DIRECTORIES[entry['directory']]} {entry['tag']}"
    formats = entry.get("formats", [])
    if formats and len(formats) < len(FORMATS):
        where += " · " + ", ".join(FORMATS[f] for f in formats)
    return f"<li><code>{html.escape(entry['name'])}</code> <span class=\"text-muted\">{html.escape(where)}</span></li>"


def video_item(entry):
    """One video key, with what keeps it when that is not a switch."""
    kept = f" <span class=\"text-muted\">{html.escape(entry['kept'])}</span>" if "kept" in entry else ""
    return f"<li><code>{html.escape(entry['key'])}</code>{kept}</li>"


def code_item(text):
    return f"<li><code>{html.escape(text)}</code></li>"


def listing(heading, items):
    """A heading with its list, or nothing when the list is empty."""
    return f"<h3>{heading}</h3><ul>{''.join(items)}</ul>" if items else ""


def sections(data, titles, labels):
    """The page's three lists as HTML: always kept, kept with a switch, left out.

    `labels` holds the page's own words for "Photos", "Videos" and the left-out kinds."""
    photos, videos = data["photos"], data["videos"]
    always = listing(labels["photos"], [photo_item(e) for e in photos["allowed"] if "switches" not in e]) + listing(
        labels["videos"], [video_item(e) for e in videos["allowed"] if "switches" not in e])
    used = {s for e in photos["allowed"] + videos["allowed"] for s in e.get("switches", [])}
    unknown = sorted(used - set(titles))
    if unknown:
        raise FileDataError(f"{SOURCE} names the switches {', '.join(unknown)}, which {TITLES} gives no title")
    switched = ""
    for switch, title in titles.items():
        switched += listing(html.escape(title), [photo_item(e) for e in photos["allowed"] if switch in e.get("switches", [])]
                            + [video_item(e) for e in videos["allowed"] if switch in e.get("switches", [])])
    left = photos["leftOut"]
    left_out = (listing(labels["photoTags"], [photo_item(e) for e in left["tags"]])
                + listing(labels["photoParts"], [code_item(e) for e in left["blocks"] + left["imageIODictionaries"]])
                + listing(labels["videoKeys"], [code_item(e) for e in videos["leftOut"]["keys"]]))
    return {"always": always, "switched": switched, "leftOut": left_out}


def build(site, out, page, version):
    """Writes /file-data.json and returns the page."""
    raw, data, titles = load(site.ROOT)
    t = site.texts(page, CONTENT)
    site.check_last_updated(CONTENT, page["lastUpdated"], [site.last_change(CONTENT, site.page_text), site.last_change(SOURCE)])
    try:
        lists = sections(data, titles, t)
    except FileDataError as error:
        site.fail(str(error))
    (out / DATA.lstrip("/")).write_bytes(raw)
    main = site.fill("file-data.html", {
        **t, **lists,
        "doc": site.DOC,
        "metaDl": site.META_DL,
        "lastUpdatedValue": html.escape(page["lastUpdated"]),
        "versionValue": version,
        "lastUpdatedLabel": site.md({"md": "Last updated"}),
        "versionLabel": site.md({"md": "App version"}),
    })
    return {"title": site.plain(page["title"]), "description": site.plain(page["description"]), "main": main}


def llms_lines(base, page):
    """The lines /llms.txt adds for the data file, under their own heading."""
    return ["", f"## {page['llmsHeading']['md']}", "",
            f"- [{page['llmsData']['md']}]({base}{DATA}): {page['llmsDataLine']['md']}"]
