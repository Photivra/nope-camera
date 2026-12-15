---
id: appearance
title: Appearance
summary: Choose the app's colors: one of nine themes, or your own background and text colors.
kind: task
keywords: appearance, theme, themes, colors, custom colors, background, light, white, pink, look of the app
index: Appearance = q.appearance; Themes > #theme; Custom Colors > #custom; Background color > #custom; Text and Buttons > #custom; Color theme (see); Light theme (see)
controls: q.appearance
screens: sheet.appearance
since: 1.1.0
related: quick-menu, night-mode, presets
tests: AppearanceTests, NopeThemeTests, AppearanceSheetUITests, AppearanceThemeUITests, AppearanceMeasuredUITests
---

{ui:Themes change the app's colors only. Your photos are not changed. Night Mode keeps its own colors. Presets save the theme.}

## Choose a theme {#theme}

1. Tap **Q**, then **{ui:Appearance}**, the last tile. Q closes and **{ui:Appearance}** opens.
2. Under **{ui:Themes}**, tap one: **{ui:Theme: Standard}**, **{ui:Theme: Hot Pink}**,
   **{ui:Theme: Green}**, **{ui:Theme: Red}**, **{ui:Theme: Blue}**, **{ui:Theme: Orange}**,
   **{ui:Theme: Purple and Yellow}**, **{ui:Theme: White}**, **{ui:Theme: Gray}** or
   **{ui:Theme: Custom}**. It applies at once, behind the sheet too.
3. Tap **{ui:Done}**, or swipe the sheet down.

Each tile is drawn in its own colors. Standard is the app's usual look and the default.

## Your own colors {#custom}

Under **{ui:Custom Colors}**, tap **{ui:Appearance: Background}** or **{ui:Text and Buttons}**
and pick a color. That selects **{ui:Theme: Custom}**. Your two colors are kept when you
choose another theme. The provided themes are made for strong contrast; custom colors aren't
checked.

## Good to know {#notes}

- In Night Mode the app stays red on black. You can still choose a theme: {ui:Night Mode is on. The theme you choose shows when Night Mode is off.}
  {ui:Turn off Night Mode to choose custom colors.}
- Outside Standard, warning marks are filled amber with black symbols or words, and
  **{ui:Stop}** is filled red, so they read the same in every theme.
- A preset keeps the theme it was saved with; a preset saved without a theme leaves it as it is.
  **{ui:Factory Defaults}** returns to Standard. See [Presets](topic:presets).
- The Lock Screen camera uses the theme in [its copy of your settings](topic:lock-screen-settings),
  but its Q has no Appearance tile.
- Pictures in this manual show the Standard theme.
