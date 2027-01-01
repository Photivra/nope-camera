---
id: appearance
title: Appearance
summary: Choose the app's colors: one of sixteen themes, or your own background and text colors.
kind: task
keywords: appearance, theme, themes, colors, custom colors, background, light, dark, white, pink, purple, hot pink, dark themes, look of the app
index: Appearance = q.appearance; Themes > #theme; Custom colors > #custom; Background color > #custom; Text and Buttons > #custom; Color theme (see); Light theme (see)
controls: q.appearance
screens: sheet.appearance
since: 1.1.0
related: camera-body-look, quick-menu, night-mode, presets
tests: AppearanceTests, AppearanceThemeTests, NopeThemeTests, QuickPanelTests, AppearanceSheetUITests, AppearanceThemeUITests, AppearanceMeasuredUITests
---

{ui:Themes change the app's colors only. Your photos and videos are not changed. Night Mode keeps its own colors. Presets save the theme.}

## Choose a theme {#theme}

1. Tap **Q**, then **{ui:Appearance}**, the last tile. Q closes and **{ui:Appearance}** opens.
2. Under **{ui:Themes}**, tap a swatch: **{ui:Appearance: Color}** or
   **{ui:Appearance: Dark}**. It applies at once.
3. Tap **{ui:Done}**, or swipe the sheet down.

Each swatch shows its theme's colors; the chosen one has a check mark.
**{ui:Theme: Standard}** is the default. Each dark theme, such as **{ui:Theme: Dark Pink}**, is
a near-black version of the theme beside it.

## Your own colors {#custom}

Under **{ui:Theme: Custom}**, tap **{ui:Appearance: Background}** or **{ui:Text and Buttons}**
and pick a color. That selects **{ui:Theme: Custom}**. Your two colors are kept when you
choose another theme. The provided themes are made for strong contrast; yours are used
exactly as picked.

## Good to know {#notes}

- In Night Mode the app stays red on black. You can still choose a theme: {ui:Night Mode is on. The theme you choose shows when Night Mode is off.}
  {ui:Turn off Night Mode to choose custom colors.}
- Outside Standard, warning marks are filled amber with black symbols or words, and
  **{ui:Stop}** is filled red, so they read the same in every theme.
- A preset keeps the theme it was saved with; a preset saved without a theme leaves it as it is.
  **{ui:Factory Defaults}** returns to Standard. See [Presets](topic:presets).
- The Lock Screen camera uses the theme in [its copy of your settings](topic:lock-screen-settings),
  but its Q has no Appearance tile.
- This manual's pictures show Standard.
