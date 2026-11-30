# Group M: About and first run (#139, #144)

Branch `n110-M`, from `int-1.1.0` at `883a567` (T1 and B merged). Plan: [1.1.0.md](../1.1.0.md), 3.17, 3.22, 5.3 (row M) and 5.9 (M leaves `GuideView.swift`); design: [release-1.1.md](../../design/release-1.1.md), sections 14 and 16, strings 130 to 141 (section 23), figures `release-1.1/feedback-about.svg` and `release-1.1/welcome-signing.svg`; decision 26 (the Honesty review in the built app) and decision 54 (a) (the AGENTS.md sentence on the mail link, applied by K).

No setting, no flag, no Q tile. No new capability: no mail framework, no network code, no pasteboard code, no query for installed apps or mail accounts.

## What changed

### #139 "Cryptographically signed"

- **`Sources/NopeUI/FirstRunView.swift`:** Welcome statement 2 is string 130, "You can cryptographically sign each photo, so anyone can check that the file hasn't changed since it was signed. Signing is off until you turn it on." (`Honesty` table, as before; the comment says why "cryptographically" is here and what the sentence must not claim). The screen's layout is unchanged: the statements already scroll above a pinned Continue.
- **`store/metadata/en-US/description.txt`:** the first sentence is string 133 ("…can cryptographically sign each one, and keeps nothing that tracks you."). The rest of the description and the promotional text ("Signing if you want it.") are unchanged (design 23, note on 130 to 133). 1,983 characters of 4,000; `scripts/check-store.sh` passes.
- **`GuideView.swift`:** not changed (plan 5.9: the 1.0.0 guide has no sentence about signing).
- **Sign Each Photo's explanation (string 131): not changed here.** Its call site is `Sources/NopeUI/SettingsScreen.swift`, `privacySection` (the `ExplainedToggle` of Sign Each Photo), not `PrivacySettingsView.swift` as the plan's 3.17 says; `PrivacySettingsView.swift` holds no signing text. `SettingsScreen.swift` is C's in this wave (and H's in wave 2), so the change is handed over (below).
- Existing UI tests that matched the old statement, `StatusLineUITests.testFirstRunDarkAndLight` and `NopeAppUITests.testFirstRunStatementsThenTheCameraPrompt`, now match string 130 (one line each; neither file is another wave 1 group's). They find it by its label with a predicate (`element(_:labeled:)`, new in `FeedbackUITests.swift`): string 130 is too long for `staticTexts[…]`, which throws "Invalid query - string identifier".

### #144 Send Feedback, and Report a Problem on GitHub

- **New `Sources/NopeCore/FeedbackMessage.swift`:** one pure value: `address` (`hello@photivra.com`), `subject`, `lines` (the app's version and build, the system's version), `body` (the two lines joined by CRLF), `link` and `url` (the mail link, each field percent-encoded as UTF-8 with only RFC 3986's unreserved characters left as they are, by RFC 6068). `urlScheme` names the scheme without its colon, so other code (the debug tool) can recognize the link without spelling it out. `appVersion(from:)` reads the version and build from Info.plist values; `systemVersion(_:)` gives "27.2" or "26.5.1". It is the only app code that builds a mail link; the literal scheme with its colon appears nowhere in app code.
- **`Sources/NopeUI/AboutScreen.swift`:**
  - The header "Feedback" has its own key, `About section: Feedback` with the English value "Feedback", because the catalog's "Feedback" is the Accessibility page's header for haptics and spoken feedback.
  - Two new sections between Source Code and App Store, as the figure's panel A draws them: **Feedback** (header) with Send Feedback and its footer (strings 136 and 136b, two paragraphs), then a headerless section with Report a Problem on GitHub and its footer (string 139).
  - **Send Feedback** is a `Button`, so its tap learns from `OpenURLAction`'s completion whether the link opened; it is read as a link like the other rows (link trait added, button trait removed), value `hello@photivra.com`, hint "Opens Mail." (string 137), identifier `settings.about.sendFeedback`.
  - **When the system reports `false`** (panel C): the address appears under the row as its own selectable `Text` (`textSelection(.enabled)`, identifier `settings.about.feedbackAddress`; VoiceOver label "Email address" with the address as its value, as the Source Code row reads; no button trait; owner decision 5), string 141 replaces the footer's first paragraph, the second paragraph (136b) stays, and string 141 is posted once as a VoiceOver announcement; focus is not moved. The state is the screen's `@State`: it lasts until About is closed (popped or Settings closed) or a later tap opens the mail app; opening a page from About and coming back keeps it (owner decision 3).
  - **Report a Problem on GitHub** is a `Link` to `https://github.com/Photivra/nope-camera/issues`, value `github.com/Photivra/nope-camera/issues` (design 14), hint "Opens in your browser." (the Privacy Policy row's string), identifier `settings.about.reportProblem`. A link that does not open shows nothing, as for Source Code.
  - The draft (string 140): `AboutScreen.feedbackMessage(info:system:)` localizes the subject and the two lines ("Photivra Nope Camera %@ (%@)", "iOS %@" with an iPad variant "iPadOS %@" in the catalog) and builds the `FeedbackMessage`. Nothing else goes into it.
  - The doc comment of `AboutScreen` describes the section and why it is allowed (a tap, the system's own text selection).
- **New `App/NopeApp/DebugTools/SimulatedMailOpen.swift`** (Debug only): `-NopeSimulatedMailOpen <answers>`, a comma-separated list of `fail` and `open`, one per tap on Send Feedback, the last repeated. It sets the environment's `openURL` to an action that answers mail links from the list (`.discarded` for `fail`, `.handled` for `open`, which opens nothing) and hands every other link to the system. The Simulator has no mail app, so the UI tests need it to show a later tap opening the link.
- **`App/NopeApp/DebugTools/SimulatedAppStore.swift`:** its `Override` (the About screen's simulation, already applied by the app's screen) also applies `SimulatedMailOpen.Override()`. This keeps `App/NopeApp/NopeApp.swift`, J's in this wave, untouched. The file is in no group's list.

## Tests

- **Unit, new `Tests/NopeCoreTests/FeedbackMessageTests.swift`:** the address and scheme; the figure's draft, its exact link (`…?subject=Photivra%20Nope%20Camera%20feedback&body=Photivra%20Nope%20Camera%201.1.0%20%2857%29%0D%0AiOS%2027.2`); three versions, builds and system versions read back through `URLComponents`; characters that need encoding (`& = % # ? +`, CRLF, letters outside ASCII) encoded and read back unchanged, the query still two fields; the draft holds nothing but the address, the subject and the two lines (the link is made of exactly them, and the value stores only `subject` and `lines`); the unreserved set; `appVersion(from:)` with both keys, none and the wrong types; `systemVersion(_:)` with and without a patch number.
- **Unit, new `Tests/NopeUITests/FeedbackDraftTests.swift`:** the localized subject and lines for given Info.plist values and system versions, with characters that need encoding; the defaults (this app, this system); the issues link (`https`, the value without the scheme); string 141's English.
- **UI, new `App/NopeAppUITests/FeedbackUITests.swift`** (an extension of `NopeAppUITests`, in `RateOrReviewUITests.swift`'s pattern):
  - `testFeedbackSectionHasBothLinksBetweenSourceCodeAndAppStore`: both rows are links with their labels and values (the GitHub value exactly), the header, both footers (string 136 with "iPadOS" on iPad, 136b, 139), no address before a failure, the order Source Code < Send Feedback < Report a Problem < Rate or Review; audits.
  - `testWhenMailDoesNotOpenTheAddressShowsUntilALaterTapOpensIt`: with `fail,open`, the address appears below the row as one static text, label "Email address", value the address, string 141 replaces the first paragraph and 136b stays; the audit passes; touch and hold on the address brings the system's Copy; a later tap (answered "opened") removes the address and the sentence and brings the footer back.
  - `testTheAddressGoesWhenAboutIsClosed`: after a failure, back to Settings and About again: no address, no sentence, the footer.
  - `testTheAddressStaysAfterAPageOpenedFromAbout`: after a failure, the license page and back: the address and string 141 are still shown (owner decision 3).
  - `testFeedbackAtTheLargestTextSize`: audits with the Dynamic Type and clipped-text checks, before and after the failure.
  - `testFeedbackRightToLeft`: Send Feedback's text is in the row's right half; the address's value is the address character for character; audits.
  - `testFeedbackInNightModeIsAllRed`: with the address shown, no pixel outside the back button that is not red or black; audit.
  - XCUITest can't read a VoiceOver hint or hear an announcement: "Opens Mail.", "Opens in your browser." and the single announcement of string 141 are for the manual VoiceOver pass, as for Rate or Review.
  - All seven are in `scripts/ui-test-shards.txt`, each in the shard with the least time on each device, at twice the local time with an "e".
- No audit exception: the first version's exception for the address's label is removed with owner decision 5.

### Results (2026-11-29, iOS 27.2 Simulator, Xcode 27.2)

First version (slot 5): see the history of this file; every test below was run again on the final tree.

Final tree, after the owner's decisions (slot 2: "n110 slot2 iPhone" and "n110 slot2 iPad"):

- `xcodebuild build-for-testing`, scheme `NopeApp` (`generic/platform=iOS Simulator`, own DerivedData): passes.
- Unit tests, scheme `NopeKit-Package`, on "n110 slot2 iPhone", with coverage and the atomic counters: 1,648 tests pass (269, 56, 35, 1,159 and 129). `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 9,061/9,061 lines, 4,818/4,818 regions; the other three unchanged at 100%).
- `scripts/check-architecture.sh`, `check-security.sh` (and `test-check-security.sh`), `check-manual.sh`, `check-localization.sh`, `check-store.sh`, `ui-test-shards.sh check`: pass. `check-repo.sh` fails only on `llms.txt` not listing the notes files (as on B's branch).
- UI tests, with `scripts/run-ui-test-shard.sh --only`, once per test and device (no retry): the seven new tests and the nine existing About tests (the six Rate or Review tests, `testSourceCodeIsAnHTTPSLink`, `testPrivacyPolicyIsAnHTTPSLink`, `testGuideOpensFromSettingsAndAbout`).
  - **iPhone:** 16 of 16 pass on this tree, as committed.
  - **iPad:** 16 of 16 pass on a build of this tree with group M's catalog entries added locally and not committed (the iPadOS variant of string 136 exists only in the catalog, edited at integration). Without them, the iPad assertions of string 136 fail, because iPad shows the key ("iOS") until the variant is added.
- The first-run tests (`testFirstRunDarkAndLight`, `testFirstRunStatementsThenTheCameraPrompt`, `testFirstRunLargestTextAndRightToLeft`, `testFirstRunAtTheLargestTextSizeAndRightToLeft`) passed on both devices on the first version; the decisions changed nothing they cover, so they were not run again (one run per tree and environment for what a change can affect).
- Fixed on the way in the first version, each a test fault, not load: the first-run tests' query (string 130 is too long for `staticTexts[…]`); `testWhenMailDoesNotOpen…` checked string 141 before the footer below the address was laid out, and pressed the middle of the address's row, beside the text, where no menu opens.
- Not run: the full shards and the watch tests (integration); a real mail app (device check 22, above).

## Strings

Added (the catalogs are edited at integration, plan 5.1). Keys are what the code uses; table, variants and comments as in the code:

| # | Table | Key (English) | Notes |
| --- | --- | --- | --- |
| 130 | Honesty | You can cryptographically sign each photo, so anyone can check that the file hasn't changed since it was signed. Signing is off until you turn it on. | Replaces "You can sign each photo, so changes can be detected. Signing is off until you turn it on.", which becomes stale; H |
| 134 | Localizable | About section: Feedback | English value "Feedback" (its own key: "Feedback" exists for the Accessibility page's haptics header) |
| 135 | Localizable | Send Feedback | |
| 136 | Honesty | Opens Mail with a message to hello@photivra.com. It starts with the app's version and your iOS version; you can edit or delete them. Photivra Nope Camera sends nothing itself. | Device variants: `ipad` says "your iPadOS version"; `iphone` and `other` as the key; H |
| 136b | Honesty | If you write, your message and your email address are forwarded to us by Cloudflare Email Routing and stored by our email provider. We use them only to answer you. We delete messages after 1 year, and sooner if you ask. | The support page's sentence (`site/content/support.json`, `emailNote`), word for word; H |
| 137 | Localizable | Opens Mail. | |
| 138 | Localizable | Report a Problem on GitHub | |
| 139 | Honesty | Opens in your browser. Issues are public and need a free GitHub account. Don't include personal information, and attach a photo only if you're willing to make it public: a photo can carry its location and other details. | H |
| 140 | Localizable | Photivra Nope Camera feedback | The draft's subject |
| 140 | Localizable | Photivra Nope Camera %@ (%@) | English value `Photivra Nope Camera %1$@ (%2$@)` |
| 140 | Localizable | iOS %@ | Device variants: `ipad` "iPadOS %@"; `iphone` and `other` "iOS %@" |
| — | Localizable | Email address | VoiceOver label of the shown address (owner decision 5); comment: "VoiceOver name of the project's email address, shown on the About screen when the mail link did not open; the address itself is read as its value." |
| 141 | Localizable | Mail didn't open. You can write to this address from any mail app. Touch and hold the address to copy it. | |

Reused: "Opens in your browser." (Honesty, the Privacy Policy row's hint) as Report a Problem's hint. String 133 is in `description.txt`, not a catalog. String 131 is handed over (below); string 132 is K's.

Without the catalog entries the app shows each key, which is the English, except the two iPad variants: until they are added, iPad shows "iOS" in the footer and the draft. The iPad assertion of string 136 in `FeedbackUITests` passes only with them (see the results).

## Hand-offs

- **Sign Each Photo's explanation, string 131 (integration, after C is merged; `SettingsScreen.swift` is C's in wave 1):** in `SettingsScreen.privacySection`, the `ExplainedToggle`'s explanation becomes "Adds a cryptographic signature to each photo. It lets anyone check that the photo hasn't changed since it was signed. The signature names Photivra Nope Camera and its version as the maker. It is not proof: anyone could make a file that says the same." (`Honesty` table; the comment drops "Keep \"nope.\" unchanged" and says the full name is kept and "cryptographic" is the first mention of signing on the screen). The old key becomes stale. A UI test asserting it (Settings, the Sign Each Photo row's explanation, at the default and largest text sizes) goes with it; no existing UI test matches the old explanation. `manual/en-US/sign-each-photo.md` quotes the old sentence as a `{ui:…}` token (MW, below).
- **Group J (`scripts/check-security.sh` and its test, wave 1):** the rule of plan 3.22: a mail link (`mailto:`) in app code anywhere but `Sources/NopeCore/FeedbackMessage.swift` fails, with a passing and a failing case in `scripts/test-check-security.sh`. On this branch no app file but `FeedbackMessage.swift` builds the link, and that file spells the scheme as `"\(Self.urlScheme):"`, so the rule may match the literal or `urlScheme`; `SimulatedMailOpen.swift` compares `url.scheme` with `FeedbackMessage.urlScheme` and holds no address. `check-security.sh` passes unchanged on this branch.
- **Group K (AGENTS.md, decision 54 (a), sentence 2):** in "Prevention first", after the sentence on `https` links: "A `mailto:` link to the project's own address may open the mail app, only when the person taps it." Also K's: string 132 (Honesty, Signing Is Your Choice) and `docs/PRIVACY.md` (the Feedback draft: what it holds, that the app sends nothing).
- **Site and design documents, "cryptographically" (owner decision 4; review finding 1; not M's files this wave: K or MS):**
  - `site/content/home.json`, `description`: "…can cryptographically sign each one, and keeps nothing that tracks you." (the rest unchanged);
  - re-render `site/assets/social.png` with the new sentence: check that it fits and that the file stays within its 120 KB budget;
  - `docs/design/nope-site.md`, lines 75 and 412: the same sentence;
  - redraw `docs/design/screens/site-home*.html` (`site-home`, `site-home-before`, `site-home-light`, `site-home-large-text`).
- **Settings search (owner decision 2; `SettingsSearch.swift` is C's in wave 1, so after C is merged, by integration or the next group with the file):**
  - Two `SettingsID` cases on About: `sendFeedback = "settings.about.sendFeedback"` and `reportProblem = "settings.about.reportProblem"`, in the `.more` group with About's other rows, opening `.about`, titled with "Send Feedback" and "Report a Problem on GitHub". In `AboutScreen.swift` their `accessibilityIdentifier(…)` become `.settingsRow(.sendFeedback)` and `.settingsRow(.reportProblem)` (same identifiers, so the UI tests don't change).
  - Keywords: `LocalizedStringResource("Search keywords: Send Feedback", defaultValue: "feedback, email, mail, contact", …)` and `LocalizedStringResource("Search keywords: Report a Problem on GitHub", defaultValue: "bug, issue, problem, report, GitHub", …)`, with comments in the pattern of the others ("Settings search keywords for … separated by commas. Not shown on screen."; GitHub is a product name).
  - Rate or Review's keywords lose "feedback": `"rate, review, rating, App Store"`.
  - `testSettingsSearchFindsRateOrReview` searches "rating" only (it now also searches "feedback"), and a new search test finds Send Feedback for "feedback", "email", "mail" and "contact", and Report a Problem on GitHub for "bug", "issue", "problem", "report" and "GitHub"; `SettingsSearchTests` gets the matching unit cases. The new strings are listed for the catalog.
- **Group W (#147, wave 2):** About is longer; `testSourceCodeIsAnHTTPSLink` swipes up to six times to the link, which is above the new sections, so it is not affected.
- **MW (the manual):** `about-and-licenses.md`, "What it shows": add, after Source Code, **{ui:Send Feedback}** (opens Mail with a draft to the project's address that starts with the app's and the system's versions; the app sends nothing; if Mail doesn't open, the address is shown to copy) and **{ui:Report a Problem on GitHub}** (opens the project's issues in the browser; issues are public and need a free GitHub account); keywords "feedback, email, mail, contact, bug, issue, report"; `tests:` the seven `FeedbackUITests`. `sign-each-photo.md` quotes string 131 once it is built. No topic quotes Welcome statement 2.
- **Design document:** in `docs/design/release-1.1.md`, section 14, "States of the section", reword "The state lasts until the About screen is left" to "…until the About screen is closed" (owner decision 3: opening a page from About keeps it).
- **A catalog test (integration, with the catalog entries):** a `NopeUITests` unit test that reads `Localizable.xcstrings` and `Honesty.xcstrings` and asserts the `ipad` device variants: "iPadOS %@" for "iOS %@", and "…your iPadOS version…" for string 136 (and `iphone` and `other` as the key). Without it, the iPad variants are checked only by the iPad UI test of string 136.
- **Device check 22 (the phone sitting):** Send Feedback with Mail set up (the draft: address, subject, the two lines, nothing else); Mail deleted; Mail installed with no account; a third-party app set as the default mail app (which app opens, and whether iOS reports the open as successful); and whether VoiceOver's announcement of string 141 is cut off by the layout change or focus.
- **Integration:** the strings above; `docs/api/` (new public `FeedbackMessage`); `docs/ARCHITECTURE.md`'s `NopeCore` API list if it lists every public type; `llms.txt` lists this file (or the notes are removed, 5.6); CHANGELOG, for example: "About has a Feedback section: Send Feedback opens Mail with a draft to the project's address that starts with the app's and the system's versions, and Report a Problem on GitHub opens the project's issues. The Welcome screen and the store description say photos can be cryptographically signed."; redraw `docs/design/screens/first-run*` and the About screens.

## Decisions (owner, 2026-11-29, after the design lead's review: merge)

1. **String 131** is changed at integration after group C is merged, not by group M (hand-off above).
2. **Settings search:** "feedback, email, mail, contact" find Send Feedback; "bug, issue, problem, report, GitHub" find Report a Problem on GitHub; "feedback" is removed from Rate or Review. Handed over (above), since `SettingsSearch.swift` is C's this wave.
3. **The shown address** clears only when About is closed, as built; a UI test pins it (`testTheAddressStaysAfterAPageOpenedFromAbout`); the design's wording "left" becomes "closed" (hand-off).
4. **The site** says "can cryptographically sign each one" as the store does; the site, its social image and the design documents are handed over (above).
5. **The address's VoiceOver label** is "Email address", with the address as the value, as the Source Code row does; the audit exception is removed.

The review's other fixes are in: `FeedbackDraftTests` no longer has a test that only drew the screen; the right-to-left test's comment says what it checks; the translator comments in the local catalog script match the code's (checked by script for every new key).
