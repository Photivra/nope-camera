"""Checks String Catalogs given as arguments. Used by check-localization.sh."""
import json
import re
import sys

# The languages the app ships in. English is the development language; a catalog entry
# without an English value uses its key as the English text.
LOCALES = ["en"]
STATES = {"translated", "needs_review"}

# The app's name (issue #183; docs/design/release-1.1.md, section 35; plan decision 64): a sentence
# in the interface's catalogs (Settings, the guide, the Honesty screen, the Welcome screen, the
# camera's sheets, the viewer and Photo Details) names the app "Photivra Nope Camera", then "the
# app". "nope." stays only as the wordmark, the name under the icon, and inside a quoted Siri
# phrase or permission prompt. The wordmark and the camera's branding are not catalog strings.
NAME_RULE_DIRS = ("Sources/NopeUI/Resources/",)
# Text that may hold "nope.": the site's address, and a quoted Siri phrase (“Take a photo with nope.”).
NAME_ALLOWED_PATTERNS = [re.compile(r"nope\.photivra\.com"), re.compile(r"“[^”]*nope\.[^”]*”")]
# Strings that keep "nope." by the allowed list, each with its reason.
NAME_ALLOWED_KEYS = {
    # The name under the icon: these send the person to the app's page in the system Settings
    # app, or name a permission there, where iOS lists the app as "nope.".
    "To take photos, turn on camera access for nope. in the Settings app.",
    "Not saved: nope. isn't allowed to add photos. You can allow it in the Settings app.",
    "Reason: nope. isn't allowed to add photos.",
    "Location access is off for nope., so photos can't include a location. To add one, allow location access in Settings.",
    "Location stays off, because location access isn't allowed for nope. You can allow it in Settings.",
    # Waiting for the owner (docs/plans/notes-1.1/K.md, "Questions"): the guide's title, which
    # the manual's design keeps as "How to Use nope.", and the compare view's three labels.
    "How to Use nope.",
    "Guide card: How to use nope.",
    "Search keywords: How to Use nope.",
    "nope. Only",
    "nope.: %@",
    "Split: %@ nope., %@ phone processing",
}


def texts(key, entry):
    """The key and every English value of an entry."""
    values = [key]
    localization = entry.get("localizations", {}).get("en", {})
    if "stringUnit" in localization:
        values.append(localization["stringUnit"].get("value", ""))
    values.extend(unit.get("value", "") for unit in variation_units(localization))
    return values


def names_app_as_nope(key, entry):
    """Whether a string says "nope." outside the allowed list."""
    if key in NAME_ALLOWED_KEYS:
        return False
    for text in texts(key, entry):
        for pattern in NAME_ALLOWED_PATTERNS:
            text = pattern.sub("", text)
        if re.search(r"(?<![\w.])nope\.", text):
            return True
    return False


def variation_units(localization):
    """Every string unit under a localization's variations (plural or device), at any depth."""
    units = []
    for cases in localization.get("variations", {}).values():
        for case in cases.values():
            if "stringUnit" in case:
                units.append(case["stringUnit"])
            units.extend(variation_units(case))
    return units


failures = []
for path in sys.argv[1:]:
    with open(path, encoding="utf-8") as handle:
        catalog = json.load(handle)
    for key, entry in catalog.get("strings", {}).items():
        if entry.get("shouldTranslate") is False:
            continue
        if any(part in path.replace("\\", "/") for part in NAME_RULE_DIRS) and names_app_as_nope(key, entry):
            failures.append(f"{path}: '{key}' says \"nope.\"; a sentence names the app \"Photivra Nope Camera\", then \"the app\"")
        if not entry.get("comment", "").strip():
            failures.append(f"{path}: '{key}' has no translator comment")
        localizations = entry.get("localizations", {})
        for locale in sorted(set(localizations) - set(LOCALES)):
            failures.append(f"{path}: '{key}' has a {locale} translation; only {', '.join(LOCALES)} ships")
        for locale in LOCALES:
            localization = localizations.get(locale, {})
            unit = localization.get("stringUnit")
            # App Shortcuts phrases (AppShortcuts.xcstrings) are string sets: one or more
            # phrases per language, all with the same state.
            string_set = localization.get("stringSet")
            if "variations" in localization:
                # Plural (or device) variations: every case needs a value and a reviewed state.
                units = variation_units(localization)
                if not units or not all(u.get("value", "").strip() for u in units):
                    failures.append(f"{path}: '{key}' has no {locale} value")
                elif not all(u.get("state") in STATES for u in units):
                    failures.append(f"{path}: '{key}' in {locale} has a variation that is not translated or needs_review")
                continue
            if locale == "en" and unit is None and string_set is None:
                continue  # The key itself is the English text.
            values = [unit.get("value", "")] if unit is not None else (string_set or {}).get("values", [])
            state = (unit if unit is not None else string_set or {}).get("state")
            if not values or not all(value.strip() for value in values):
                failures.append(f"{path}: '{key}' has no {locale} value")
                continue
            if state not in STATES:
                failures.append(f"{path}: '{key}' in {locale} has state '{state}'")

if failures:
    print("\n".join(f"localization: {failure}" for failure in failures))
    sys.exit(1)
print(f"localization checks passed ({len(sys.argv) - 1} catalogs)")
