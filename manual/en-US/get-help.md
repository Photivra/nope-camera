---
id: get-help
title: Report a problem or ask a question
summary: Write to the project from About with Send Feedback, or report a problem on GitHub, and what each one sends.
kind: task
keywords: feedback, email, mail, contact, bug, issue, report, support, help, question, github, problem
index: Help = settings.help; Help button; Question mark, at the top of a page or sheet; Send Feedback > #mail = settings.about.sendFeedback; Report a Problem on GitHub > #github = settings.about.reportProblem; Feedback, on the About screen > #mail; Contact (see); Support (see); Bug report (see)
settings: settings.about.sendFeedback, settings.about.reportProblem, settings.help
since: 1.1.0
claims: C4
related: about-and-licenses, devices, no-connections
tests: FeedbackUITests, FeedbackMessageTests, FeedbackDraftTests, HelpLinksUITests, BarButtonUITests
---

For how a feature works, open [Help](settings:settings.help) in Settings first, or tap the question mark at the top of a page or sheet. The app makes no network connections, so it can't send a report by itself. You write, from
your own mail app or browser.

## Write to the project {#mail}

1. Open [About and Licenses](settings:settings.about).
2. Tap **{ui:Send Feedback}**. Mail opens with a new message to hello@photivra.com.
3. Write your message, then send it from Mail.

The message starts with two lines: the app's version and your system's version. You can edit
or delete them. The app sends nothing itself.

If Mail doesn't open, the address appears under the row. Touch and hold it to copy it, and
write from any mail app.

## Report a problem on GitHub {#github}

1. Open [About and Licenses](settings:settings.about).
2. Tap **{ui:Report a Problem on GitHub}**. The project's issues open in your browser.

Issues are public and need a free GitHub account. Don't include personal information, and
attach a photo only if you're willing to make it public: a photo can carry its location and
other details.

## What to include {#include}

- The app's version, from About.
- Your device model and its system version.
- What you did, what you expected, and what happened instead.

## Good to know {#notes}

- If you write, your message and your email address are forwarded by Cloudflare Email
  Routing and stored by the project's email provider. They are used only to answer you, and
  deleted after a year, or sooner if you ask.
