# Mod Configuration Menu documentation

Baldur's Gate 3 Mod Configuration Menu (`BG3MCM` or MCM) is a mod framework created by [Volitio](https://next.nexusmods.com/profile/Volitio) that provides a centralized in-game UI, enabling players to intuitively manage mod settings and/or custom UIs defined by mod authors. It provides an API for registering configuration menus and manipulating persistent user preferences via checkboxes, numbers, text inputs, lists, combos/dropdowns, radio buttons, sliders, color pickers, keybindings, etc.

Most importantly, **it allows authors to have a robust JSON-like configuration experience without spending hours writing a configuration system, and it's easy enough to integrate** that even novice modders can quickly add support for it in their own mods.

This documentation is aimed at mod authors who want to integrate their mods with MCM. If you are a player looking to use MCM to configure mods, please refer to the [Nexus Mods page](https://www.nexusmods.com/baldursgate3/mods/9162 'MCM on Nexus Mods') for instructions. This documentation provides a centralized and thorough guide on the concepts behind MCM, the features it provides to mod authors, and how to integrate MCM into your mod.
For mod-list visibility, see [Hide and show mod entries](#hide-and-show-mod-entries). Collection curators can [share mod-list visibility](#share-mod-list-visibility).
You can also use the table of contents below to navigate to a desired section.
**You may also use this [custom GPT](https://chatgpt.com/g/g-69095e14686481918fb288289170e87b-mcmgpt) to ask questions about MCM.**

## Quick-start guide

If you're looking to quickly integrate MCM into your mod, here's the process at a glance:

1. **Create an `MCM_blueprint.json`** file in the same folder as `meta.lsx`
2. **Add MCM as a dependency** in your mod's `meta.lsx` file ([guide here](/en/Tutorials/General/Basic/adding-mod-dependencies)) or add `"Optional": true` to your blueprint file.
3. **Replace code** related to settings in your mod with MCM API calls: **get settings' values with `MCM.Get("settingId")`.**
*(MCM adds a global `MCM` table to SE mods providing all [MCM functions that can be used](#mcm-api-functions))*

> It's **recommended to just pick an existing blueprint** from MCM-integrated mods **and adapt it**, such as:
> [Auto Send Food To Camp](https://github.com/AtilioA/BG3-auto-send-food-to-camp/blob/main/Auto%20Send%20Food%20To%20Camp/Mods/AutoSendFoodToCamp/MCM_blueprint.json)
> [Smart Autosaving](https://github.com/AtilioA/BG3-smart-autosaving/blob/main/Smart%20Autosaving/Mods/SmartAutosaving/MCM_blueprint.json)
> [MCM demo](#mcm-demo) (as of MCM 1.23)
An [LLM](https://chatgpt.com/g/g-69095e14686481918fb288289170e87b-mcmgpt) is likely able to adapt them into a different blueprint, especially if you also provide it MCM's [blueprint schema](https://raw.githubusercontent.com/AtilioA/BG3-MCM/refs/heads/main/.vscode/schema.json) for context.
{.is-success}

**That's it for a basic integration**! MCM will warn you about mistakes in your code or blueprint file.
The rest of this documentation provides detailed explanations of these steps and advanced features.

> For basic integration, the important sections are *[Defining a blueprint](#defining-a-blueprint)* and *[Using values from MCM](#using-values-from-mcm)*.
If you're interested in keybindings, see *[Adding a keybinding](#adding-a-keybinding)*.
{.is-success}

## Table of Contents

- [Mod Configuration Menu documentation](#mod-configuration-menu-documentation)
  - [Quick-start guide](#quick-start-guide)
  - [Table of Contents](#table-of-contents)
  - [Features for mod authors](#features-for-mod-authors)
  - [Concepts](#concepts)
  - [Integrating MCM into your mod](#integrating-mcm-into-your-mod)
    - [Defining a blueprint](#defining-a-blueprint)
      - [The MCM Schema](#the-mcm-schema)
        - [IDE support](#ide-support)
        - [Schema main components](#schema-main-components)
      - [HiddenFromList: Default mod-list visibility](#hiddenfromlist-default-mod-list-visibility)
      - [ListFolder: Default mod-list folder](#listfolder-default-mod-list-folder)
      - [VisibleIf: Conditional visibility](#visibleif-conditional-visibility)
    - [Widget reference](#widget-reference)
      - [int](#int)
      - [float](#float)
      - [checkbox](#checkbox)
      - [text](#text)
      - [enum](#enum)
      - [radio](#radio)
      - [slider\_int](#slider_int)
      - [slider\_float](#slider_float)
      - [drag\_int](#drag_int)
      - [drag\_float](#drag_float)
      - [list\_v2](#list_v2)
      - [color\_picker](#color_picker)
      - [color\_edit](#color_edit)
      - [keybinding\_v2](#keybinding_v2)
      - [event\_button](#event_button)
  - [MCM API functions](#mcm-api-functions)
    - [Use the `MCM` API, not `Mods.BG3MCM` internals](#use-the-mcm-api-not-modsbg3mcm-internals)
      - [Core API](#core-api)
      - [EventButton API](#eventbutton-api)
      - [Keybinding API](#keybinding-api)
      - [Enum API](#enum-api)
      - [List API](#list-api)
      - [Store API](#store-api)
        - [Choose a JSON Store file](#choose-a-json-store-file)
        - [Unreadable JSON Store files](#unreadable-json-store-files)
      - [Window and tab APIs](#window-and-tab-apis)
      - [Deprecated Functions](#deprecated-functions)
      - [Table-based arguments](#table-based-arguments)
    - [Using values from MCM](#using-values-from-mcm)
    - [Adding a keybinding](#adding-a-keybinding)
      - [Defining a keybinding](#defining-a-keybinding)
      - [Registering a keybinding callback](#registering-a-keybinding-callback)
      - [Client vs. Server execution](#client-vs-server-execution)
    - [Inserting custom UI elements](#inserting-custom-ui-elements)
    - [Defining lists](#defining-lists)
      - [list\_v2 schema reference](#list_v2-schema-reference)
      - [Inserting suggestions for ListV2 settings](#inserting-suggestions-for-listv2-settings)
  - [Listening to MCM events](#listening-to-mcm-events)
  - [How validation works](#how-validation-works)
  - [Localization support](#localization-support)
  - [Ported IMGUI icons](#ported-imgui-icons)
  - [Notification API](#notification-api)
    - [Features](#features)
    - [Example usage](#example-usage)
  - [MCM (1.23) integration showcase/demo](#mcm-123-integration-showcasedemo)
  - [Hide and show mod entries](#hide-and-show-mod-entries)
  - [Organize the mod list](#organize-the-mod-list)
  - [Share mod-list visibility](#share-mod-list-visibility)
  - [Closing words](#closing-words)

## Features for mod authors

Below are listed some nice features that MCM provides to mod authors:
> • ***Easy to use***: MCM provides a simple and intuitive way to define your mod's settings. Integrating MCM into your mod only requires creating a simple blueprint JSON file and replacing a few lines of code;
>
> • ***UI without writing client-side code***: MCM handles the UI for you, so you don't have to write any client-side code or learn the IMGUI API to display your mod's settings, since IMGUI is only available on the client side.
>
> • ***Simplifies settings management***: MCM takes care of saving and loading your mod's settings automatically, so you don't have to build an entire configuration system to manage JSON files. MCM has 18k+ lines of code so that ***you*** don't have to deal with that.
>
> • ***Instant saving and loading***: Unlike the traditional way of handling settings, MCM-integrated mods update settings in real-time as they are changed, without requiring save reloads;
>
> • ***Minimizes user error***: MCM handles the UI and validation of settings, reducing the risk of user error when configuring your mod and encouraging them to do so safely. By skipping the need for manual editing of configuration files, a very common source of errors, users are less likely to encounter issues or need to ask how to configure your mod.
>
> • ***Validation checks***: MCM runs dozens of validation checks to ensure that your blueprint for integration was correctly written, while providing detailed error messages if something is wrong. It also validates the settings' values at runtime to ensure that they respect the defined constraints, which is especially useful if JSON settings files were manually edited, something that is supported by MCM;
>
> • ***Keybinding management***: MCM offers a robust system for managing keybindings. This feature allows you to easily define, update, and persist keyboard bindings directly from the MCM window, while easily registering callbacks for your actions. With built-in conflict resolution, you can focus on your mod's functionality without having to write custom input event code, and minimizing conflicts with other mods.
>
> • ***Supports bespoke UI injection***: MCM allows you to inject your own UI elements into the MCM UI, so you could even have a mix of MCM-generated UI and your own custom UI in the same mod. This is useful when your mod has specific features to expose in the UI that are largely unrelated to configuration;
>
> • ***Notification API***: Exposes an IMGUI notification API that allows mods to easily create customizable notifications with options for title, message, duration, and custom buttons.
>
> • ***Cross-mod settings access***: The unified config approach promoted by MCM allows for straightforward access to settings from other mods, as arbitrary implementations are mostly eliminated, facilitating compatibility and interoperability.
>
> • ***Doesn't clutter UI***: MCM centralizes settings for all mods that use it, so you don't have to worry about cluttering players' screens with yet another IMGUI window, thinking when should it initialize, activate, or even about keybindings - and possible conflicts thereof - for  showing such windows. Users will have a familiar (Noesis) button in the ESC and main menus for opening MCM.
> • Furthermore, you can conditionally hide elements of your configuration based on settings' values (by using `VisibleIf`, more details below).
>
> • ***Robustness***: MCM has more than 40 automated server-side tests aiming to ensure that it works as expected, edge cases are handled, and errors are gracefully reported without halting the framework or game; errors from one mod won't affect the others.
>
> • ***UI agnostic***: MCM was designed to be, first and foremost, a standalone configuration manager. This means that even if support for IMGUI were to be entirely removed or replaced, the underlying structure of MCM would still function correctly;
 > • This also means that **users who can't see the IMGUI window will still have MCM working as a config manager**.
>
> • ***Multiple profiles***: MCM has support for creating, saving, loading, and deleting multiple configuration profiles, which is useful for mod authors to separate their testing configurations while developing mods;
>
> • ***Localization support***: MCM supports localizing mod settings, allowing you to optionally provide translations for different languages.
{.is-success}

On top of it all, if you currently offer multiple mod versions with different code to avoid dealing with the complexities of providing settings, you can simplify this by using a single version with MCM to introduce options. This approach allows you to avoid creating and maintaining several different .pak releases for your mods.

You can even integrate MCM as an optional requirement (with hardcoded defaults or MCM values if present), although that takes a bit more effort than just adding it as a standard requirement.

## Concepts

First, let's establish some important concepts so that we're on the same page when discussing MCM. These will be used throughout the documentation:

>**Setting**: A **single configuration option** that can be set by the user.
>**Config/Configuration/Settings**: All the possible settings; the **entire set of settings** for a mod.
>**Blueprint**: Defines the **structure of a mod's configuration for MCM** to use (with a `MCM_blueprint.json` file); written by you.
>**MCM Schema**: Dictates the **structure of the blueprint**; is the 'metaschema'; defined by MCM.
{.is-info}

Additionally, MCM follows [semantic versioning](https://semver.org/spec/v2.0.0-rc.2.html). MAJOR updates would probably mean introducing breaking changes to blueprints. I currently don't have any plans for a MAJOR update.

## Integrating MCM into your mod

Mod authors need to integrate their mods with MCM for their settings to appear in the UI. The subsections below go in detail about this process, but it is essentially done in two steps:

  1. **Define the blueprint JSON** file for your mod's settings and **place it alongside your mod's `meta.lsx`** file.
  2. Replace your mod's logic for reading/writing settings with calls using the `MCM` API, using settings' IDs as defined in the blueprint.

Anything else is a matter of updating objects (if you're storing values in tables, for example), adding custom UI (very situational) and creating hotkeys (MCM 1.19+).

> It's **extremely recommended to define Mod Configuration Menu as a dependency in your `meta.lsx` file**. This allows the game and mod managers to ***ensure*** that MCM is loaded ***before** your own mod* - eliminating the need to instruct users to do so manually and avoiding incorrect reports/troubleshooting when they don't! See our [guide for adding dependencies](/Tutorials/General/Basic/adding-mod-dependencies).
> • [Example for listing two dependencies in a meta.lsx file, one being BG3MCM](https://github.com/AtilioA/BG3-mod-uninstaller/blob/main/Mod%20Uninstaller/Mods/ModUninstaller/meta.lsx#L7-L24 'Mod Uninstaller with two dependencies, one being BG3MCM'); (Volition Cabinet is not required for MCM)
> • You can set dependencies and their minimum required versions. It is also recommended to **always set the required version (`Version64`) of MCM to the version you're using** during the development of your mod.
**MCM 1.14+ also verifies dependencies' versions and warn users if they have outdated versions of any mods.**
{.is-warning}

### Defining a blueprint

How does MCM know what settings your mod has? How does it know which ones are numbers, which are checkboxes, what their default values should be, or how to show them nicely in the MCM window?

The `MCM_blueprint.json` file is how you specify your mod's configuration definition; this JSON file will define how your settings are to be structured, what are their name, input type, default, etc., allowing for automatic generation of a user-friendly interface and validation of user-set values.

> **Recap**: a blueprint is a JSON file that defines the structure of your mod's configuration settings. It is used by MCM to generate the UI and validate the settings for you. It should be named `MCM_blueprint.json` and placed alongside your mod's `meta.lsx` file.
{.is-info}

#### The MCM Schema

The MCM Schema dictates how you should structure your blueprint file, and you can [get it from GitHub](https://github.com/AtilioA/BG3-MCM/blob/main/.vscode/schema.json).

> You can also get the [MCM IDE Helpers from GitHub](https://github.com/AtilioA/BG3-MCM/blob/main/MCMIdeHelpers.lua).
{.is-info}

This schema file can be used to **write and validate** your `MCM_blueprint.json` file, as it will help enforcing the intended structure of the MCM Schema in your blueprint file, ensuring that it is correctly formatted and adheres to it.

##### IDE support

**While not mandatory, it is highly recommended to set the schema up** in a code editor. By adding this JSON schema entry to your settings in VSCode, for example, you can easily write and validate your blueprint files:

1. Press F1, type and select 'Open User Settings (JSON)'
2. Copy the following and paste inside the main object of the JSON you just opened:

```json
"json.schemas": [
  {
    "fileMatch": [
      "MCM_blueprint*.json"
    ],
    "url": "https://raw.githubusercontent.com/AtilioA/BG3-MCM/main/.vscode/schema.json"
  }
],
```

3. This might require a Reload Window or just reopening your editor, but you're done! You won't need to do this again, and the schema file will be always up-to-date with MCM releases.

\* Alternatively, you can replace the `url` value with the path to the schema JSON file (e.g., where you place IDEHelpers or Osi.lua files). However, only do so if you have problems with the URL above.

You can also use a service like <https://www.jsonschemavalidator.net/s/cV447mjH> by pasting your blueprint in the right pane; however, that can be cumbersome, and you'd have to paste the latest schema in the left to make sure you're not using an older version. Prefer the aforementioned method.

> Having the schema file set up in your IDE will help you write the blueprint file correctly, without having to guess the structure or wonder if you're missing something. A few minor features, such as `ModName` (to replace the string used for your mod's name) are only documented by the JSON schema.
{.is-info}

> It's **recommended to just pick an existing blueprint** from MCM-integrated mods **and adapt it**.
> For reference, you can check out the following examples:
> [Auto Send Food To Camp](https://github.com/AtilioA/BG3-auto-send-food-to-camp/blob/main/Auto%20Send%20Food%20To%20Camp/Mods/AutoSendFoodToCamp/MCM_blueprint.json)
> [Smart Autosaving](https://github.com/AtilioA/BG3-smart-autosaving/blob/main/Smart%20Autosaving/Mods/SmartAutosaving/MCM_blueprint.json)
> [Preemptively Label Containers](https://github.com/AtilioA/BG3-preemptively-label-containers/blob/main/Preemptively%20Label%20Containers/Mods/PreemptivelyLabelContainers/MCM_blueprint.json)
> [MCM demo](#mcm-demo) (as of MCM 1.23)
{.is-success}

##### Schema main components

Following are the main components of the MCM Schema. Don't stress over this too much, **the schema file will guide you while writing blueprints if you have set it up, and MCM will warn you about problems during runtime.**

<details>
<summary> MCM Schema breakdown </summary>

- **Organizational structure**: the MCM Schema defines a hierarchical organization using `Tabs` and `Sections`:
  - `Tabs`: Serve as top-level organizational units in the MCM. Each tab can exclusively contain either `Sections` or standalone `Settings`.
    - `Sections`: Sub-divisions within tabs to group related settings.

  - **`Settings`**:
    - `Id`: A unique string identifier for each setting, similar to a variable name in your code; used to reference the setting programmatically.
    - `Name`: The readable name of the setting as to be displayed in the MCM.
    - `Type`: Defines the data type and ultimately the UI representation of the setting, with supported types including `int`, `float`, `checkbox`, `text`, `enum`, `radio`, `slider_int`, `slider_float`, `drag_int`, `drag_float`, `color_picker`, `color_edit`;
    - `Default`: Specifies the initial value of the setting used during initialization or when a reset is needed. Supports various data types (`integer`, `number`, `boolean`, `string`, `object`, `null`) depending on the setting type.
    - `Description` and `Tooltip`: Textual explanations of the setting's purpose and usage, where `Description` is visible below the setting's widget and `Tooltip` appears on hover. It is required to have at least one of these.
    - `Options`: Additional parameters that tailor the setting's behavior, applicable to certain types like `enum`, `radio`, sliders and drags. This includes:
      - `Choices`: The options to be made available for `enum` and `radio` types.
      - `Min` and `Max`: Boundary values for types such as `slider`/`drag`.
      - `Step`: The increment/decrement step for `slider` buttons. Defaults to `1` for `slider_int` and `0.1` for `slider_float`.
      - `Multiline`: Whether the text input should be multiline, used for `text` type.
    - `VisibleIf`: Allows defining a simple boolean expression that determines the visibility of a setting (also tab or section) based on the values of other settings.

</details>

Thus, the main content of the blueprint is defined in the `Tabs` and `Settings` properties.
Within each tab, you can define either `Sections` or a list of `Settings`. Sections provide a way to group related settings together under a header.

For a compact section containing only checkboxes, use `"Options": { "CheckboxColumns": 2 }` (2 or 3 columns). Checkboxes appear left to right in blueprint order. Use `SectionDescription` for shared text and each checkbox's `Tooltip` for individual help. Setting IDs, values, and defaults are unchanged. Hidden checkboxes leave empty slots without shifting other checkboxes into earlier columns; row height can still change. The column count does not change as the window resizes. Omit the option to use the vertical layout; mixed sections or invalid column counts also use the vertical layout.
Each setting has an `Id`, `Name`, `Type`, `Default` value, and at least a `Tooltip` or a `Description`. Each setting `Id` must be unique across the entire blueprint, and that is validated by one of the many validation checks MCM performs.

Future versions of MCM might make this structure less strict, allowing nesting tabs inside sections and vice-versa.

> If your [mod is symlinked](https://wiki.bg3.community/en/Tutorials/ScriptExtender/GettingStarted#h-4-symlinking 'Symlinking mods tutorial'), you can try out changes to your mod's blueprint in-game by using `reset` in the console without having to restart the game every time you make a change to the blueprint file.
{.is-info}

</details>

#### HiddenFromList: Default mod-list visibility

Set the optional top-level boolean `HiddenFromList` in `MCM_blueprint.json` to choose the starting location of your mod's entry. It defaults to `false` (visible). Use `true` for entries players rarely open, such as libraries with debug settings. Place it alongside top-level fields such as `ModName` and `KeybindingSortMode`:

```json
{
  "SchemaVersion": 1,
  "ModName": "Example Library",
  "HiddenFromList": true,
  "Settings": [
    {
      "Id": "debug_logging",
      "Name": "Debug logging",
      "Type": "checkbox",
      "Default": false,
      "Tooltip": "Log extra information for troubleshooting."
    }
  ]
}
```

MCM resolves mod-list visibility in this order:

1. **Player choice:** An explicit Hide (`true`) or Show (`false`) takes precedence, including choices supplied by a collection.
2. **Author default:** Without a player choice, MCM uses the blueprint's `HiddenFromList` value.
3. **Visible fallback:** Without an author default, MCM shows the entry in the main list.

Players who have made no explicit choice follow updated author defaults on the next load.

This field only changes the entry's location in MCM. Settings and keybindings continue to work. For distribution of choices across multiple mods, see [Share mod-list visibility](#share-mod-list-visibility).

#### ListFolder: Default mod-list folder

Set the optional top-level string `ListFolder` in `MCM_blueprint.json` to suggest a folder for your mod's entry, for example `"ListFolder": "Libraries"`. Mods with the same folder name appear together. Without a folder default, the entry appears in the main list.

The player's saved folder choice takes precedence, including an explicit choice to move the entry to the main list. A hidden entry remains in Hidden mods until shown. See [Organize the mod list](#organize-the-mod-list).

#### VisibleIf: Conditional visibility

A special property in the MCM Schema is `VisibleIf`. You can use it to conditionally show or hide Tabs, Sections, and individual Settings based on other settings' current values (having primitive values, i.e.: boolean, number, string).

- Supported on: `Tab`, `Section`, and `Setting` objects in your blueprint
- Evaluation: runs against current in-memory values
- Default logic: all conditions are combined using a boolean `AND` unless you set `LogicalOperator` to `"or"`

Shape:

```json
"VisibleIf": {
  "LogicalOperator": "and", // or "or" (optional; defaults to "and")
  "Conditions": [
    {
      "SettingId": "<id-of-another-setting>",
      "Operator": "==",           // one of: ==, !=, >, <, >=, <=
      "ExpectedValue": true // some primitive value of the same type as the setting
    }
  ]
}
```

Notes and limitations:

- `SettingId` must reference a valid Setting `Id` in the same blueprint.
- Hiding a container (Tab/Section) hides all of its children regardless of their own `VisibleIf`.
- `VisibleIf` controls visibility only. The values of the settings are not modified and are left as they are; if you hide a Setting that has value `true`, it will still be read as `true`.

<details><summary>VisibleIf example usage</summary>

1) Show a Setting only for a specific enum option:

```json
{
  "Id": "custom_seed",
  "Name": "Custom Seed",
  "Type": "int",
  "Default": 0,
  "VisibleIf": {
    "Conditions": [
      { "SettingId": "randomization_mode", "Operator": "==", "ExpectedValue": "Custom" }
    ]
  },
  "Tooltip": "Only used when Mode is Custom."
}
```

2) Show a Section only when a toggle is enabled:

```json
{
  "SectionId": "advanced",
  "SectionName": "Advanced Options",
  "VisibleIf": {
    "Conditions": [
      { "SettingId": "enable_advanced", "Operator": "==", "ExpectedValue": true }
    ]
  },
  "Settings": [ /* ... */ ]
}
```

</details>

### Widget reference

This section summarizes each supported `Type` in `MCM_blueprint.json`, cross-referenced against the schema. It focuses on widget behavior, required vs. optional fields, and per-widget options. For schema setup in your editor, see [IDE support](#ide-support). Dedicated sections for keybindings and lists are available below.

Note: All widget types require at least one of `Description` or `Tooltip`.

#### int

- **Renders as**: Integer input field.
- **Best for**: Whole-number values like counts.
- **Required fields**: `Default` (integer).
- **Options**: None.
- **Caveats**: Non-integer input will be rejected or coerced to an integer.

#### float

- **Renders as**: Float input field.
- **Best for**: Decimal values such as percentages or multipliers.
- **Required fields**: `Default` (number).
- **Options**: None.
- **Caveats**: Value should be a number; avoid using for discrete choices that belong in `enum`/`radio`.

#### checkbox

- **Renders as**: Standard on/off checkbox.
- **Best for**: Boolean toggles.
- **Required fields**: `Default` (boolean).
- **Options**: None.
- **Caveats**: Prefer for simple on/off features.

#### text

- **Renders as**: Single-line text input by default.
- **Best for**: Short user-provided strings.
- **Required fields**: `Default` (string).
- **Optional fields**:
  - `Options.Multiline`: When `true`, the input renders as a multi-line text box instead of a single line.

If you need structured input, consider `list_v2` or multiple settings instead of parsing free-form text.

#### enum

- **Renders as**: Dropdown list.
- **Best for**: Selecting exactly one choice from a longer list.
- **Required fields**: `Default` (string); `Options.Choices` (array of strings).
- **Optional fields**:
  - `Options.Dynamic` (`boolean`): When `true`, MCM accepts any value for this enum during validation. This is intended for runtime-defined enums where choices are injected later.
- **Caveats**: For non-dynamic enums, `Default` should match one of the `Choices`. For dynamic enums, call `MCM.Enum.SetChoices(...)` and let MCM coerce invalid stored values to a safe fallback.

#### radio

- **Renders as**: Radio buttons (only one can be selected).
- **Best for**: Small, visible sets of choices.
- **Required fields**: `Default` (string); `Options.Choices` (array of strings, minimum 1).
- **Options**: None beyond `Choices`.
- **Caveats**: Use `enum` for long lists; `radio` is best for a short, visible set.

#### slider_int

- **Renders as**: Integer slider.
- **Best for**: Choosing a whole-number value within a range.
- **Required fields**: `Default` (integer); `Options.Min` and `Options.Max` (numbers).
- **Optional fields**:
  - `Options.Step`: Increment for the slider buttons (default `1`).

#### slider_float

- **Renders as**: Float slider.
- **Best for**: Choosing a decimal value within a range.
- **Required fields**: `Default` (number); `Options.Min` and `Options.Max` (numbers).
- **Optional fields**:
  - `Options.Step`: Increment for the slider buttons (default `0.1`).

#### drag_int

- **Renders as**: Draggable integer input.
- **Required fields**: `Default` (integer); `Options.Min` and `Options.Max` (numbers).
- **Options**: None beyond `Min`/`Max`.

#### drag_float

- **Renders as**: Draggable float input.
- **Required fields**: `Default` (number); `Options.Min` and `Options.Max` (numbers).
- **Options**: None beyond `Min`/`Max`.

#### list_v2

- **Renders as**: Modern list editor that replaced the deprecated `list` type. Provides a text input for adding items, per-item enable toggles, and optional search.
- **Best for**: Managing collections (allow/deny lists, presets, etc.).
- **Required fields**: `Default` (object). In practice, defaults are expected to follow the list format used by MCM (`Enabled` and an `Elements` array of `{ name, enabled }` entries).
- **Optional fields**:
  - `Options.PageSize`: Items shown per page (integer; clamped between 5 and 20, defaults to 5 in code).
  - `Options.ShowSearchBar`: Shows the search bar for filtering items (`true` by default; set to `false` to hide it).
  - `Options.ReadOnly`: When `true`, hides the add-element input and reset button while still allowing toggles.
  - `Options.AllowReordering`: When `true`, adds Move Up / Move Down buttons to each element.
  - `Options.Suggestions`: Array of strings shown as suggestions while typing (can also be injected dynamically via `MCM.List.InsertSuggestions`).
- **Caveats**:
  - MCM automatically migrates old `list` settings to `list_v2` when the setting ID stays the same. Plan for this if you previously used `list`.
  - For advanced usecases (such as dynamic suggestions), the full value schema and the runtime shape returned by `MCM.Get` / `MCM.List.GetRaw`, see the [list_v2 schema reference](#list_v2-schema-reference) and the [list section](#defining-lists).

#### color_picker

- **Renders as**: Full color picker with a square picker area plus RGBA input fields.
- **Best for**: Choosing colors with both visual and numeric control.
- **Required fields**: `Default` (array of numbers, typically RGBA in the 0–1 range).
- **Options**: None.
- **Caveats**: Ensure your mod code expects an array (not a hex string).

#### color_edit

- **Renders as**: Compact color editor showing only RGBA fields.
- **Best for**: Quick numeric tweaks to RGBA values.
- **Required fields**: `Default` (array of numbers, typically RGBA in the 0–1 range).
- **Options**: None.
- **Caveats**: Same data shape as `color_picker`; only the UI differs.

#### keybinding_v2

- **Renders as**: Hotkey configuration that appears in MCM's Hotkeys page.
- **Best for**: Configurable actions that need keybindings.
- **Required fields**: `Default` (object with one `Keyboard` or `Mouse` config, optionally `Enabled`).
- **Optional fields**:
  - `Options.ShouldTriggerOnKeyDown`: Trigger when the key is pressed (default `true`).
  - `Options.ShouldTriggerOnKeyUp`: Trigger when the key is released (default `false`).
  - `Options.ShouldTriggerOnRepeat`: Trigger repeatedly while held (default `false`).
  - `Options.IsDeveloperOnly`: Hide unless developer mode is enabled (default `false`).
  - `Options.BlockIfLevelNotStarted`: Block in menus before the level starts (default `false`).
  - `Options.PreventAction`: When `true`, blocks the game's original action (default `true`).
  - `Options.AllowConflict`: Allow this action to share an exact combo with another MCM action (default `false`).
- **Caveats**:
  - Hotkeys do nothing unless you register a callback with `MCM.Keybinding.SetCallback`; see [Adding a keybinding](#adding-a-keybinding).
  - A binding has one primary input: either a keyboard key or mouse button 1 through 10. Keyboard modifiers can be combined with either device.

#### event_button

- **Renders as**: Button that triggers a Lua callback when clicked.
- **Best for**: One-off actions rather than stored values.
- **Optional fields**:
  - `Default`: Not applicable (buttons don't store values).
  - `Options.ConfirmDialog`: Confirmation dialog config with `Title`, `Message`, `ConfirmText`, `CancelText` (all required if provided).
  - `Options.Cooldown`: Seconds between clicks (`-1` for infinite cooldown, `0`/undefined for none).
  - `Options.Icon`: Icon config (`Name` required, optional `Size` with `Width`/`Height`).
  - `Options.Label`: Override the button label text.
- **Caveats**: Ensure your mod registers the button callback in code (see the EventButton API) or the click will have no effect.

## MCM API functions

As of version 1.14+, MCM introduces a global `MCM` table (can be called anywhere in your code) that simplifies MCM usage such as access and modification of settings' values. This should be used for any operations with MCM, avoiding usage of `Mods.BG3MCM` internals unless explicitly stated in the documentation; see [Use the `MCM` API, not `Mods.BG3MCM` internals](#use-the-mcm-api-not-modsbg3mcm-internals) for the do/don't.

> • All `modUUID` parameters are optional and default to the UUID of the mod that calls the function.
> • Client-only functions will not exist on the server context.
> • For full details and up-to-date signatures, see the code in BG3MCM's `MCMAPIMethods.lua` file.
{.is-info}

### Use the `MCM` API, not `Mods.BG3MCM` internals

MCM's public API is the global `MCM` table (see [MCM API functions](#mcm-api-functions)).
`Mods.BG3MCM.*` (such as `MCMAPI` and `IMGUIAPI`) is MCM's internal implementation. It is **not** covered by compatibility guarantees, and MCM will warn once per session if your mod accesses it.
Use it only when you deliberately need a workaround for a missing public feature. In that case, please let me know, so it can become a proper API.

| Don't do (internal API) | Do instead (public API) | Why |
| --- | --- | --- |
| `Mods.BG3MCM.MCMAPI:GetSettingValue(id, uuid)` | `MCM.Get(id)` or `MCM.Get({ settingId = id, modUUID = uuid })` | `MCM` is injected per-mod with the correct UUID default |
| `Mods.BG3MCM.MCMAPI:SetSettingValue(...)` and other `MCMAPI:*` calls | `MCM.Set`, `MCM.Store.*`, `MCM.Enum.*`, `MCM.List.*` | Same coverage; table-based arguments preferred since MCM 1.38 |
| `Mods.BG3MCM.MCMAPI:GetModBlueprint(uuid)` + `setting.Default = value` | `MCM.Set(settingId, value)` (or `MCM.Store` for non-blueprint state) | Mutating `Default` may corrupt validation and repair; presets should set values, not fake defaults |
| `Mods.BG3MCM.IMGUIAPI:findWidgetForSetting(...)` + `widget._field = value` | No public equivalent: use `MCM.EventButton.*`, `MCM.InsertModMenuTab`, or file an MCM issue if you really need it for some reason | IMGUI widgets are internal; `_defaultValue` and widget methods are not stable APIs |

For any other `Mods.BG3MCM.*` access, please ask on Discord or file an MCM issue on GitHub. This exists for deliberate workarounds, but please raise awareness if you find yourself needing it, so that a proper API can be added.

```lua
-- DO: read and write settings from your own mod (UI syncs automatically)
local value = MCM.Get({ settingId = "mySetting" })
MCM.Set({ settingId = "mySetting", value = 42 })

-- DON'T: reach into internals to do the same
-- local value = Mods.BG3MCM.MCMAPI:GetSettingValue("mySetting", ModuleUUID)
-- Mods.BG3MCM.MCMAPI:GetModBlueprint(ModuleUUID).Tabs[1].Settings[1].Default = 42
```

Also remember:

- Use `list_v2` and `keybinding_v2`; the `list` and `keybinding` types are deprecated
- `MCM.Get`/`MCM.Set` work on both client and server; `MCM.Keybinding.*`, `MCM.EventButton.*`, and `MCM.OpenMCMWindow` are client-only as of 1.41.

#### Core API

| Function | Description | Client | Server |
|----------|-------------|:------:|:------:|
| `MCM.Get(settingId, modUUID?)` | Gets the value of a setting | ✅ | ✅ |
| `MCM.Set(settingId, value, modUUID?, shouldEmitEvent?)` | Sets the value of a setting | ✅ | ✅ |

#### EventButton API

<details>
<summary>Blueprint example</summary>

```json
"Id": "EventButtonExample",
  "Name": "Event Button example",
  "Type": "event_button",
  "Description": "Click this button to trigger an action in the mod.",
  "Options": {
      "ConfirmDialog": {
          "Title": "Confirm Action",
          "Message": "Are you sure you want to perform this action?",
          "ConfirmText": "Yes, do it",
          "CancelText": "No, cancel"
      },
      "Cooldown": 5,
      "Icon": {
          "Name": "Skill_Fighter_ActionSurge"
      },
      "Label": "Fallback Button"
  },
  "Tooltip": "Click this button and see a confirmation dialog.",
  "Handles": {
        "NameHandle": "h...",
        "DescriptionHandle": "h...",
        "EventButtonHandles": {
            "ConfirmDialogHandles": {
                "TitleHandle": "h...",
                "MessageHandle": "h...",
                "ConfirmTextHandle": "h...",
                "CancelTextHandle": "h..."
            },
            "LabelHandle": "h..."
        }
    }
```

</details>
These methods operate on `event_button` 'settings'.

| Function | Description | Client | Server |
| ---------- | ------------- | :------: | :------: |
| `MCM.EventButton.IsEnabled(buttonId, modUUID?)` | Returns `true` if the event button is enabled, `false` if disabled, or `nil` if not found | ✅ | ❌ |
| `MCM.EventButton.ShowFeedback(buttonId, message, feedbackType, modUUID?, durationInMs?)` | Shows a feedback message for an event button. `feedbackType` can be `"success"`, `"error"`, `"info"`, or `"warning"` | ✅ | ❌ |
| `MCM.EventButton.RegisterCallback(buttonId, callback, modUUID?)` | Registers a callback for an event button | ✅ | ❌ |
| `MCM.EventButton.UnregisterCallback(buttonId, modUUID?)` | Unregisters a callback for an event button | ✅ | ❌ |
| `MCM.EventButton.SetDisabled(buttonId, disabled, tooltipText?, modUUID?)` | Sets the disabled state and optional tooltip for an event button | ✅ | ❌ |

#### Keybinding API

These methods operate on `keybinding_v2` settings.

| Function | Description | Client | Server |
| ---------- | ------------- | :------: | :------: |
| `MCM.Keybinding.Get(settingId, modUUID?)` | Gets a human-readable keybinding string | ✅ | ❌ |
| `MCM.Keybinding.GetRaw(settingId, modUUID?)` | Gets raw keybinding data | ✅ | ❌ |
| `MCM.Keybinding.SetCallback(settingId, callback, modUUID?)` | Registers a callback for a keybinding | ✅ | ❌ |
| `MCM.Keybinding.SetKeyDownCallback(settingId, callback, modUUID?)` | Registers a callback for key down or mouse press | ✅ | ❌ |
| `MCM.Keybinding.SetKeyUpCallback(settingId, callback, modUUID?)` | Registers a callback for key up or mouse release | ✅ | ❌ |

#### Enum API

These methods operate on `enum` settings.

| Function | Description | Client | Server |
|----------|-------------|:------:|:------:|
| `MCM.Enum.SetChoices(settingId, choices, modUUID?)` | Replaces the runtime `Choices` for an enum setting with a given table of strings. If the current value is no longer valid, MCM falls back to the blueprint default when available, otherwise to the first injected choice. | ✅ | ✅ |

Use this for runtime-defined dropdowns whose available options are discovered after startup or refreshed while the game is running.
You must use `Options.Dynamic = true` in the blueprint.

The call also emits `MCM_Enum_Choices_Updated` with the authoritative `value` after reconciliation.

#### List API

These methods operate on `list_v2` settings.

| Function | Description | Client | Server |
| ---------- | ------------- | :------: | :------: |
| `MCM.List.GetEnabled(listSettingId, modUUID?)` | Gets a set of enabled items: keys are item names, values are always `true` | ✅ | ✅ |
| `MCM.List.GetEnabledNames(listSettingId, modUUID?)` | Gets an array of enabled item names, in list order | ✅ | ✅ |
| `MCM.List.GetRaw(listSettingId, modUUID?)` | Gets raw list setting data | ✅ | ✅ |
| `MCM.List.IsEnabled(listSettingId, itemName, modUUID?)` | Returns true when both the list and the specified item are enabled | ✅ | ✅ |
| `MCM.List.SetEnabled(listSettingId, itemName, enabled, modUUID?, shouldEmitEvent?)` | Sets the enabled state of a list item | ✅ | ✅ |
| `MCM.List.InsertSuggestions(listSettingId, suggestions, modUUID?)` | Inserts suggestions below the input of a `list_v2` widget | ✅ | ❌ |

Both getters return only enabled items, and return nothing when the whole list is disabled. `GetEnabled` is a set, so iterate its keys. Use `GetEnabledNames` when you need an array or the user's order:

```lua
-- Set: the item name is the key; the value is always true
for name in pairs(MCM.List.GetEnabled("my_list")) do
    _P(name)
end
if MCM.List.GetEnabled("my_list")["SomeStatus"] then
    -- "SomeStatus" is enabled
end

-- Array: values are item names, in list order
for _, name in ipairs(MCM.List.GetEnabledNames("my_list")) do
    _P(name)
end
```

#### Store API

The Store API allows mods to persist custom key-value data independently of the blueprint system. Starting with **MCM 1.40+**, it supports multiple storage backends, including Script Extender's ModVars (save-scoped) and JSON files (global).

#### Mod variables and loose JSON files

Use the source selector at the top of the MCM sidebar. Each view keeps its own selection while you switch views.

- **Settings** shows the usual mod settings, profiles and hotkeys.
- **JSON** lists `.json` files in `Script Extender/` on your local machine. Files are matched to loaded mods by folder name, normalized name, or mod UUID; unmatched files are grouped into **Other: Configs & Settings**, **Other: Presets & Profiles**, **Other: Unmatched Files**, and **Other: Dumps & Caches**. Files are parsed only when opened; invalid or files larger than 1 MiB are skipped. Check the file name before editing. **Filter mods or files** matches mod names, UUIDs and file names. **Refresh list** next to the filter rescans for added, renamed and removed files. **Apply** or **Apply all** writes directly to the file. Some mods read files only at startup.
- **ModVars** shows values mods use while you play. The host can switch between **Server** and **Client**. The list shows only mods with supported values on the selected side, and **Refresh list** rescans for new variables. Other players see their client values. Make a backup save first. Some variables track game state. Only edit ModVars if you know what you are doing.

In **ModVars** and **JSON**, filter by mod name or UUID. Small groups that contain only values (up to 20 entries) open as collapsed sections on the current page. Larger groups or groups that contain more groups open by selecting them. Empty groups are disabled. Select a name in the path, or a hidden level from **...**, to return to that level. Numbers in brackets are numeric keys. Hover over a label to see its original key and value type. Select **Apply** on a row, or **Apply all** in the header to apply pending edits across all pages and levels. **Refresh values** reloads the editor and discards unapplied edits. Save the game to keep persistent server changes. The mod controls persistence, write access and sync.

Authors can disable discovery without a blueprint. Include `Mods/<your mod directory>/MCM_DisableDiscovery.txt` in the mod package. Its contents do not matter. The browser checks the file before each read and write. This does not disable the Store API.

Some mods check only whether a flag exists. Lua treats both `"true"` and `"false"` as true in such a check. Clearing a checkbox changes the stored value and does not delete the key.

The JSON storage allows saving values to JSON files without needing to define a blueprint. This is useful for storing save-independent data like user preferences and cache state.

> • **JSON storage is the default**, making Store values global across save files unless `storage = "modvar"` is specified. `modvar` is still a WIP.
> • Both backends support a `storageConfig` table with BG3SE ModVar parameters (`Client`, `Server`, `SyncToClient`, `SyncToServer`, `Persistent`, `WriteableOnClient`, `WriteableOnServer`).
> • For JSON storage, `SyncToClient` defaults to `true` and `SyncToServer` defaults to `false`. For example, explicitly set `SyncToServer = true` in your `storageConfig` if client-side modifications need to propagate back to the server during the same live session.
> • The Store API is type-safe and supports custom validation.
{.is-info}

| Function | Description | Client | Server |
| ---------- | ------------- | :------: | :------: |
| `MCM.Store.RegisterVar(var, options?)` | Registers a variable with type constraints and defaults. | ✅ | ✅ |
| `MCM.Store.Get(var, modUUID?)` | Gets a stored value, or the registered default if not set | ✅ | ✅ |
| `MCM.Store.Set(var, value, modUUID?)` | Sets a stored value with automatic persistence | ✅ | ✅ |
| `MCM.Store.GetAll(modUUID?)` | Gets all stored key-value pairs for the mod | ✅ | ✅ |

<details>
<summary>Store API usage example</summary>

```lua
-- Register variables at mod initialization (e.g., in BootstrapShared.lua)
-- Defaults to 'json' storage (global)
MCM.Store.RegisterVar("difficulty_level", {
    type = "number",
    default = 1,
    validate = function(v) return v > 0 end
})

-- Register with specific SE ModVar parameters
MCM.Store.RegisterVar("player_class_custom", {
    default = "None",
    storage = "modvar",
    storageConfig = {
        SyncToClient = true, -- (default)
        Persistent = true -- (default)
    }
})

-- Register for global (JSON) persistence
MCM.Store.RegisterVar("last_opened_mod", {
    default = "",
    storage = "json"
})

-- Get and Set values
local difficulty = MCM.Store.Get("difficulty_level")
MCM.Store.Set("difficulty_level", difficulty + 1)
```

</details>

##### Choose a JSON Store file

For JSON storage, set `storageConfig.fileName` when registering a variable to choose its file inside your mod's existing Store directory. Use a filename only, such as `preferences.json`, with no directory parts or path separators. Omitting `fileName` uses `dynamic_settings.json`.

```lua
MCM.Store.RegisterVar("menu_preferences", {
    type = "table",
    default = {},
    storage = "json",
    storageConfig = {
        fileName = "preferences.json"
    }
})

-- Get and Set still use the variable name, without a filename.
local preferences = MCM.Store.Get("menu_preferences")
MCM.Store.Set("menu_preferences", { compact = true })
```

The Store directory is `Script Extender/BG3MCM/Profiles/Default/<your mod directory>/`, under `%LOCALAPPDATA%/Larian Studios/Baldur's Gate 3/`. The mod directory comes from your mod's `meta.lsx` Folder attribute. Choosing a filename changes placement within this directory. Variable names remain unique per mod across filenames; filenames do not create separate namespaces.

Re-registering a variable with the same file placement is allowed. A conflicting registration with a different filename reports an error and returns `false`, keeping the original registration and file placement. `MCM.Store.Get` and `MCM.Store.Set` keep the same arguments and use the registered placement.

Register JSON variables on each receiving side before synchronized values arrive. MCM drops a remote JSON value for an unregistered variable with a warning, before writing or relaying it. It does not replay that value after a later registration.

Register each variable with the same `storageConfig` on the server and the client. The receiving side's own registration decides whether a synced value applies, and the server's registration decides whether a client write is relayed to other clients. A sync flag set only on the sending side has no effect.

MCM uses this filename option for its own [MCM state document](#share-mod-list-visibility).

##### Unreadable JSON Store files

If a JSON Store file cannot be parsed, MCM keeps it unchanged and logs a warning. Until the file is repaired or deleted and the game reloads, its variables read as their registered default (or `nil`), and `MCM.Store.Set` returns `false`. Other Store files and blueprint settings keep working.

#### Window and tab APIs

These methods operate on the MCM window, and can be used to control the opening and closing of MCM, as well as opening a specific mod's tab.

| Function | Description | Client | Server |
| ---------- | ------------- | :------: | :------: |
| `MCM.OpenMCMWindow()` | Opens the MCM window | ✅ | ❌ |
| `MCM.CloseMCMWindow()` | Closes the MCM window | ✅ | ❌ |
| `MCM.OpenModPage(tabName, modUUID?, shouldEmitEvent?)` | Opens a specific mod's tab in the MCM window | ✅ | ❌ |
| `MCM.InsertModMenuTab(tabName?, tabCallback, modUUID?, skipDisclaimer?, tabId?)` | Inserts a custom tab, or content into an existing tab, in the MCM window | ✅ | ❌ |

#### Deprecated Functions

The following functions are deprecated and should be replaced with the new API:

- `MCM.GetList` → Use `MCM.List.GetEnabled`
- `MCM.SetListElement` → Use `MCM.List.SetEnabled`
- `MCM.SetKeybindingCallback` → Use `MCM.Keybinding.SetCallback`

#### Table-based arguments

Starting with **MCM version 1.38+**, this **API supports table-based arguments** as a better alternative to positional arguments. This pattern makes function calls more readable and self-documenting, is easier to skip optional parameters without placeholder `nil` values, allows new optional parameters to be added without breaking existing code, and has better autocomplete when using [MCMIdeHelpers](https://github.com/AtilioA/BG3-MCM/blob/main/MCMIdeHelpers.lua). Example:

```lua
MCM.EventButton.ShowFeedback({
    buttonId = "my_button",
    message = "Action completed successfully!",
    feedbackType = "success",       -- or use MCM.EventButton.FeedbackTypes.SUCCESS
    modUUID = "optional-mod-uuid",  -- Optional, will default to your mod UUID
    durationInMs = 5000             -- Optional, already defaults to 5000
})
```

### Using values from MCM

Mod authors can access the values set by the player through the MCM API from anywhere in their mod's code.

```lua
  -- Get the value of a setting with the ID "MySetting"
  local mySettingValue = MCM.Get("MySetting")
  -- Set the value of a setting
  MCM.Set("MySetting", newValue)
```

You can also listen to changes to settings values by listening to mod events like this (more on *[Listening to MCM events](#listening-to-mcm-events)*):

```lua
-- In your MCM-integrated mod's code
Ext.ModEvents.BG3MCM["MCM_Setting_Saved"]:Subscribe(function(payload)
    if not payload or payload.modUUID ~= ModuleUUID or not payload.settingId then
        return
    end

    if payload.settingId == "debug_level" then
        _D("Setting debug level to " .. payload.value)
        MyMod.DebugLevel = payload.value
    end
end)
```

Remember, SE injects a `ModuleUUID` constant that holds the value of the mod you're writing into your runtime.

### Adding a keybinding

MCM 1.19 introduces built-in support for keybinding management, allowing mods to define and register hotkeys with ease. This system provides a familiar interface for users to customize keybindings while handling conflicts automatically.

If you wanted to add a hotkey to your mod without a system like MCM, you'd have to:

- Store and load the player's chosen key combination (e.g., CTRL + J) somewhere (like a file).
- Write code to listen for key presses in the game.
- Every time a key is pressed, check if it matches the player's saved combination, then run your mod's action.
- Optionally build a UI element where the player can view and set the key combination.
- Deal with potential conflicts if another mod uses the same combination, and generally a **ton** of other edge cases not considered here.

This is a lot of work and prone to errors! MCM solves this by:

- Providing a standardized way for your mod to declare it has a keybinding action in its MCM blueprint.
- Providing a simple way for your mod to register the Lua function (*callback*) that should run when the hotkey is pressed.
- Handling all the low-level work: loading and saving keybinding preferences, UI creation, listening for input, checking against registered keybindings, detecting conflicts, and calling the correct callback function in your mod.

Essentially, you define what your hotkey action is and what code runs, and MCM handles how it's triggered by player input and managed in the UI.

#### Defining a keybinding

To define a keybinding, add it as a `keybinding_v2` setting anywhere in your mod's blueprint file. Below is an example of transitioning from the old format to the new `keybinding_v2` format:

Before (deprecated `keybinding` format):

```json
{
    "Id": "key_teleport_party_to_you",
    "Name": "Teleport party to you shortcut",
    "Type": "keybinding",
    "Default": {
        "Modifier": "LShift",
        "ScanCode": "T"
    }
}
```

Use a mouse default instead by replacing `Keyboard` with `Mouse`:

```json
"Mouse": {
    "Button": 3,
    "ModifierKeys": ["LCTRL"]
}
```

Mouse buttons 1, 2, and 3 are left, middle, and right. Buttons 4 through 10 are device-dependent additional buttons. Capturing a keyboard combo replaces any mouse combo and vice versa. Escape cancels capture; Backspace unbinds the action.

After (keybinding_v2 format):

```json
{
    "Id": "key_teleport_party_to_you",
    "Name": "Teleport party to you shortcut",
    "Type": "keybinding_v2",
    "Default": {
        "Keyboard": {
            "Key": "T",
            "ModifierKeys": ["LShift"]
        }
    },
    // Options are optional; default values are shown
    "Options": {
        "ShouldTriggerOnKeyDown": true,
        "ShouldTriggerOnKeyUp": false,
        "ShouldTriggerOnRepeat": false,
        "IsDeveloperOnly": false,
        "BlockIfLevelNotStarted": false
    }
}
```

MCM also provides additional options to control how a keybinding behaves. These options can be set within the `Options` object when defining a keybinding in the blueprint file.

Available `Options`:

| Option | Default | Description |
| -------- | --------- | ------------- |
| `ShouldTriggerOnKeyDown` | `true` | Triggers the keybinding callback when the key is pressed down. This is the default behavior. |
| `ShouldTriggerOnKeyUp` | `false` | Triggers the callback when the key is released. |
| `ShouldTriggerOnRepeat` | `false` | Continuously triggers the callback while the key is held down. |
| `IsDeveloperOnly` | `false` | Whether to hide this keybinding if developer mode is disabled. |
| `BlockIfLevelNotStarted` | `false` | Prevents the keybinding from triggering when the game level has not started yet. This is useful for actions that should only be available in-game, not in the main menu. |
| `PreventAction` | `true` | Prevents the matching keyboard event or both edges of a matching mouse click from reaching the game. |
| `AllowConflict` | `false` | Allows the action to share an exact keyboard or mouse combo with another MCM action. |
| `SkipCallback` | `false` | When `true`, MCM won't expect or warn about missing callbacks. Use this when your mod handles input via its own polling instead of relying on registering your callbacks through MCM. |

These options are not mutually exclusive, meaning authors can use any combination of them. For example, setting `ShouldTriggerOnRepeat` to `true` allows an action to repeat continuously while the key is held, which may be useful for certain keybindings. Note that the `Options` object is entirely optional and may be omitted if the default behavior is sufficient for the keybinding's needs.

#### Registering a keybinding callback

Keybindings must be registered in the client context, as user input is inherently client-sided. You only need a basic client-code setup; you can read more about it [in this guide](/Tutorials/ScriptExtender/Networking-ClientServerBasics).

To define what happens when a keybinding is triggered, register a callback using the `MCM.Keybinding.SetCallback` function available in the client context:

```lua
MCM.Keybinding.SetCallback('key_teleport_party_to_you', function(e)
    Ext.Net.PostMessageToServer("FS_TeleportPartyToYou", Ext.Json.Stringify({ skipChecks = false }))
end)
```

In this example, when the keybinding is pressed, a network message is sent to the server to execute the teleport action.
Your callback receives the raw `EclLuaKeyInputEvent` or `EclLuaMouseButtonEvent`. Mouse press maps to key down and mouse release maps to key up, so the same callback API works for both devices.

Callbacks that read keyboard-only fields such as `e.Key`, `e.Event`, `e.Modifiers`, or `e.Repeat` must account for mouse bindings, because those fields do not exist on `EclLuaMouseButtonEvent`. Use `MCM.Keybinding.GetRaw` when device-specific callback behavior is required.

#### Client vs. Server execution

MCM does not enforce whether keybinding actions should be executed on the client or server. While simple client-side actions can be handled directly in the callback, mods requiring server execution (e.g., Osiris-based actions) should use a network message, as shown above. The server context would then have a net listener, such as in this simplified example:

```lua
Ext.RegisterNetListener("FS_TeleportPartyToYou", function()
    print("Do something")
end)
```

This is a basic interaction between server and client that is often necessary when dealing with client-sided functionality. You may refer to [networking tutorials](https://wiki.bg3.community/en/Tutorials/ScriptExtender/Networking-ClientServerBasics) in this wiki.

This system provides mod authors with the flexibility to decide how their keybindings should function while ensuring ease of integration.

### Inserting custom UI elements

> Note that these methods are only available in the client context. They cannot be executed from server-side code, since UI-related functionality is strictly handled on the client side. If you're trying them out with the console, run `client` before executing these methods.
>{.is-info}

MCM allows mod authors to insert custom UI elements into the MCM UI. **This is only needed if you want to define custom IMGUI objects within MCM**, beyond what's generated via your blueprint file.
This can be done using the `InsertModMenuTab` function from the `MCM` global table added by MCM:

```lua
MCM.InsertModMenuTab("Tab name", function(tabHeader)
    local myCustomWidget = tabHeader:AddButton("My custom widget")
    myCustomWidget.OnClick = function()
        _D("My custom widget was clicked!")
    end
end)
```

This will create a new tab or insert the content at the end of an existing one.

To target a tab declared in your blueprint, pass its `TabId`. MCM matches the tab by that ID in every language, so no localized string is needed:

```lua
MCM.InsertModMenuTab({
    tabId = "presets",
    tabCallback = function(tabHeader)
        tabHeader:AddText("Rendered inside the blueprint tab with TabId 'presets'.")
    end,
})
```

MCM checks `tabId` before `tabName`. `tabName` is only required when the tab does not exist yet: MCM then creates a tab with that label. The `modUUID` defaults to the calling mod.

> You can define an entire tab's content — not just a widget — and call the `InsertModMenuTab` function to insert it into the MCM window, inside the space dedicated for your mod.
> • For reference, [Mod Uninstaller](https://www.nexusmods.com/baldursgate3/mods/9701) uses both MCM-generated and custom IMGUI elements; there's also [EasyCheat](https://www.nexusmods.com/baldursgate3/mods/9827) that leverages the `InsertModMenuTab` method to add custom logic inside MCM.
{.is-info}

### Defining lists

MCM 1.17 introduced `list_v2` to supersede the now deprecated `list` input type. It offers better UI and ergonomics, with more granular control over lists and their elements.

> MCM will automatically migrate players' old `list` values to `list_v2` if the setting ID remains the same.
> {.is-success}

`MCM.List` contains useful methods for dealing with `list_v2` settings.

#### list_v2 schema reference

A `list_v2` setting's `Default` value is an object with two keys: `Enabled` (the list on/off toggle) and `Elements` (the entries). Element keys are lowercase (`name`, `enabled`).

Example blueprint entry:

```json
{
  "Id": "ignore_weapons",
  "Type": "list_v2",
  "Name": "Ignored weapons",
  "Description": "Weapons in this list are ignored.",
  "Default": {
    "Enabled": true,
    "Elements": [
      { "name": "weapon_name", "enabled": false },
      { "name": "another_weapon_name", "enabled": true }
    ]
  },
  "Options": {
    "ReadOnly": false,
    "ShowSearchBar": true,
    "AllowReordering": true,
    "PageSize": 10,
    "Suggestions": ["weapon_name", "another_weapon_name"]
  }
}
```

**Default value keys**

| Key | Type | Notes |
| --- | --- | --- |
| `Enabled` | boolean | Master switch for the whole list. |
| `Elements` | array of objects | Each element must have `name` (a non-empty string) and optionally `enabled` (a boolean; defaults to `true` when omitted). Element keys are lowercase. |

**Options fields**

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `ReadOnly` | boolean | `false` | Hides the add-element input and the reset button. Per-item toggles stay available. |
| `ShowSearchBar` | boolean | `true` | Shows the filter input above the list. Set to `false` to hide it. |
| `AllowReordering` | boolean | `false` | Adds Move Up / Move Down buttons to each element. |
| `PageSize` | integer | `5` | Elements shown per page. Clamped between 5 and 20. |
| `Suggestions` | array of strings | `{}` | Fuzzy-matched suggestions shown in a collapsing header under the add input while typing. |

**Value shape at runtime**

MCM normalizes list values before they reach the API. `MCM.Get` and `MCM.List.GetRaw` return the lowercase shape below:

```lua
local value = MCM.Get("ignore_weapons") -- same shape as MCM.List.GetRaw("ignore_weapons")
-- value = {
--     enabled = true,
--     elements = {
--         { name = "weapon_name", enabled = false },
--         { name = "another_weapon_name", enabled = true },
--     },
-- }
```

#### Inserting suggestions for ListV2 settings

The `InsertSuggestions` method in the `MCM.List` table allows mod authors to insert suggestions/'search results' into a `list_v2` setting. This is particularly useful for providing users with dynamic suggestions based on their input as they type in the add input field of the setting.

Example: insert suggestions `a`, `b`, `c`, `aba`, `acaca`, and `abaca` into the `ignore_weapons` `list_v2` setting for the mod UUID `1c132ec4-4cd2-4c40-aeb9-ff6ee0467da8` (Auto Send Food To Camp):

```lua
-- Client context only
MCM.List.InsertSuggestions("ignore_weapons", {"a","b","c","aba","acaca","abaca"}, "1c132ec4-4cd2-4c40-aeb9-ff6ee0467da8")
```

- **listSettingId**: The string with the ID of the `list_v2` setting to receive the suggestions.
- **suggestions**: Table of strings to show as suggestions.
- **modUUID?**: Optional. Defaults to the current mod; pass a specific UUID to target another mod's UI. Must have the setting corresponding to `listSettingId` in its blueprint.

![mcm_suggestions.png](/mcm_suggestions.png)

All searches on MCM use fuzzy matching.

## Listening to MCM events

> • With the introduction of `ModEvents` in SE v18, the previous method for listening to MCM events was deprecated. MCM will maintain backward compatibility with the net message method for the time being.
> • Prior to version 1.11, mod events were handled using a workaround that relied on net messages, which were originally designed for communication within a single mod. That approach was necessary due to the absence of a dedicated mod event system in SE at that time.
{.is-warning}

<details>
<summary> Event usage prior to 1.11 (DEPRECATED) </summary>

Up to 1.10, MCM used a set of channels to communicate between the client and server. Some of these can be useful for mod authors to listen to, as they can use this to update their mod's behavior based on changes from MCM, such as when a setting is saved:

`MCM_Saved_Setting`: fired whenever a setting value has been saved and written to the settings JSON file by MCM. The payload contains the setting ID and the new value. Example usage:

```lua
-- In your MCM-integrated mod's code
Ext.RegisterNetListener("MCM_Saved_Setting", function(call, payload)
    local data = Ext.Json.Parse(payload)
    if not data or data.modGUID ~= ModuleUUID or not data.settingId then
        return
    end

    if data.settingId == "debug_level" then
        _D("Setting debug level to " .. data.value)
        MyMod.DebugLevel = data.value
    end
end)
```

Here are some other events that can be listened to:

- `MCM_Setting_Reset`: Fired when a setting is reset to its default value.
- Profile-related events:
  - `MCM_Server_Created_Profile`: Fired when a new profile is created.
  - `MCM_Server_Set_Profile`: Fired when a profile is set as the active one.
  - `MCM_Server_Deleted_Profile`: Fired when a profile is deleted.
- Other events:
  - `MCM_Mod_Tab_Added`: Fired when a mod inserts a custom tab into the MCM UI.
  - `MCM_Mod_Tab_Activated`: Fired when the user clicks a mod in the mod list in MCM's left panel.

> Always verify the `modGUID` in the payload to confirm that the event pertains to the mod of interest (typically your own, which you have global access to via `ModuleUUID`).
{.is-warning}

</details>

<details>
<summary>Event changes in 1.11</summary>
Some names were changed with this refactor:

- `MCM_Saved_Setting` -> `MCM_Setting_Saved`

- `MCM_Reset_All_Mod_Settings` -> `MCM_All_Mod_Settings_Reset`

- `MCM_Created_Profile` -> `MCM_Profile_Created`

- `MCM_Set_Profile` -> `MCM_Profile_Activated`

- `MCM_Deleted_Profile` -> `MCM_Profile_Deleted`

- `MCM_User_Opened_Window` -> `MCM_Window_Opened`

- `MCM_User_Closed_Window` -> `MCM_Window_Closed`

- `modGUID` (payload param) -> `modUUID`

These changes were implemented in a backwards-compatible way.
</details>

As of 1.11, MCM uses Script Extender's `ModEvents` to communicate between different mods. This allows mod authors to subscribe to these events and implement specific behaviors in response to changes from MCM, such as when a setting is saved:

`MCM_Setting_Saved`: fired whenever a setting value has been saved and written to the settings JSON file by MCM. The payload contains information such as the UUID of the mod that added this setting, the setting ID and the new value. Example usage:

```lua
-- In your MCM-integrated mod's code
Ext.ModEvents.BG3MCM["MCM_Setting_Saved"]:Subscribe(function(payload)
    if not payload or payload.modUUID ~= ModuleUUID or not payload.settingId then
        return
    end

    if payload.settingId == "debug_level" then
        _D("Setting debug level to " .. payload.value)
        MyMod.DebugLevel = payload.value
    end
end)
```

> Always verify the `modUUID` in the payload to confirm that the event pertains to the mod of interest (typically your own, which you have global access to via `ModuleUUID`).
{.is-warning}

Here are the events that can be listened to:

| Event name | Description | Payload content |
| ------------------------------ | ------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| `MCM_Setting_Saved` | Fired whenever a setting value has been saved and written to the settings JSON file by MCM. | `modUUID`: The UUID of the mod  </br> `settingId`: The ID of the setting  </br> `value`: The new value of the setting  </br> `oldValue`: The old value of the setting |
| `MCM_Setting_Reset` | Fired when a setting is reset to its default value. | `modUUID`: The UUID of the mod  </br> `settingId`: The ID of the setting  </br> `defaultValue`: The default value of the setting |
| `MCM_Profile_Created` | Fired when a new profile is created. | `profileName`: The name of the created profile  </br> `newSettings`: The settings of the new profile |
| `MCM_Profile_Activated` | Fired when a profile is set as the active one. | `profileName`: The name of the active profile |
| `MCM_Profile_Deleted` | Fired when a profile is deleted. | `profileName`: The name of the deleted profile |
| `MCM_Mod_Tab_Added` | Fired when a mod inserts a custom tab into the MCM UI. | `modUUID`: The UUID of the mod  </br> `tabName`: The name of the tab added |
| `MCM_Mod_Tab_Activated` | Fired when a player clicks a mod in the mod list in MCM's left panel. | `modUUID`: The UUID of the mod |
| `MCM_Mod_Subtab_Activated` | Fired when a subtab within a mod tab is activated. | `modUUID`: The UUID of the mod  </br> `subtabName`: The name of the activated subtab |
| `MCM_Enum_Choices_Updated` | Fired when runtime choices for an enum are updated through `MCM.Enum.SetChoices`. | `modUUID`: The UUID of the mod  </br> `settingId`: The ID of the enum setting  </br> `choices`: The updated runtime choices  </br> `value`: The authoritative enum value after reconciliation |
| `MCM_Window_Opened` | Fired when a player opens the MCM window. | |
| `MCM_Window_Closed` | Fired when a player closes the MCM window. | |

For the most up-to-date information, please refer to this file in the Git repository: [EventChannels.lua](https://github.com/AtilioA/BG3-MCM/blob/main/Mod%20Configuration%20Menu/Mods/BG3MCM/ScriptExtender/Lua/Shared/Helpers/Events/EventChannels.lua)

## How validation works

Validation is divided into two main categories: blueprint validation and settings validation. Blueprint validation ensures that the blueprint JSON file is correctly formatted and adheres to the MCM Schema. Settings validation, on the other hand, ensures that the actual or to-be-stored settings values are valid and respect the constraints defined in the blueprint.

MCM performs validation checks when:

- Blueprint validation:
  - Loading blueprints from the `MCM_blueprint.json`;
- Settings validation:
  - Loading settings from a JSON file (+ e.g., switching between profiles);
  - Setting values programmatically through the API;
  - Processing user input from the UI.

>• Settings not present in the blueprint will be removed from the settings JSON file;
>• Invalid settings values will be replaced with their respective default value as specified in the blueprint;
>• New settings are automatically introduced to the settings JSON file when new settings are added to the blueprint;
> **Therefore, mod authors can safely add or remove settings from the blueprint without worrying about inconsistencies in the settings JSON file.**
{.is-success}

## Localization support

In your blueprint, you can optionally define localization handles for various elements of the configuration, including:

- Tabs names and descriptions
- Sections names
- Settings names, descriptions, and tooltips
- Enum/radio choice labels

This is achieved through the use of "handles" - unique identifiers that can be used to look up the localized strings, just as used by the vanilla game. For any element that you can put a user-facing string in the blueprint, you can use a handle by adding a `Handles` object in the same level as the element, like this:

```json
{
    "TabId": "myTab",
    "TabName": "My tab default display name",
    "Handles": {
        "NameHandle": "h3b019e17g75fcg48ccg8063g4de5bfcc7792"
    }
},
```

> These handles should have been listed in a loca file in your mod in order to be used;
> • If handles are provided and their content can be retrieved, the localized string will be used instead of the usual name/description/tooltip;
> • If the handle is not found, the usual string will be used; in the above example, it would be `TabName`'s content.
{.is-info}

The [BG3 Mod Helper](https://marketplace.visualstudio.com/items?itemName=ghostboats.bg3-mod-helper) extension can help you create localization files and mass replace strings with handles conveniently added to your localization files.

## Ported IMGUI icons

MCM ships three texture atlases with icons ported from the vanilla UI. MCM registers these atlases as IMGUI icon atlases, so any mod that loads with MCM can use their icons by name.

| Atlas | Texture size | Icon sizes | Icons | Contents |
| --- | --- | --- | --- | --- |
| `UIBasic_24-96` | 2048 × 2048 | 24–96 px | 287 | Buttons, arrows, damage and resistance types, dice, status markers |
| `UIBasic_128-144` | 1024 × 1024 | 128–144 px | 46 | Class resources, spell slots, action and passive backgrounds |
| `UIOrigin_Portraits` | 1024 × 1024 | 152 px | 11 | Origin companion portraits |

To use an icon, pass its name to any IMGUI function that takes an icon:

```lua
group:AddImage("ico_exclamation_01", { 32, 32 })
group:AddImageButton("Reset", "ico_randomize_d", { 32, 32 })
```

You can also use these names in a blueprint, for example in an [`event_button`](#event_button) `Options.Icon.Name`.

Most names end with a state suffix: `_d` (default), `_h` (hover), `_p` (pressed), or `_disabled`.

> If IMGUI cannot find an icon, it creates the image with an empty `Image.Icon`. Check for that and fall back to a text button, as MCM does:
> ```lua
> local button = group:AddImageButton("Reset", "ico_randomize_d", { 32, 32 })
> if not button.Image or button.Image.Icon == "" then
>     button:Destroy()
>     button = group:AddButton("Reset")
> end```
{.is-info}

<details>
<summary><code>UIBasic_24-96</code> icon names</summary>

`btn_close_d`, `btn_close_h`, `campFollowers_btn_ico_h`, `ico_actionAcid`, `ico_actionCold`, `ico_actionFire`, `ico_actionForce`, `ico_actionLightening`, `ico_actionNecrotic`, `ico_actionTarget`, `ico_advantage`, `ico_alwaysPrepared`, `ico_avatarCloset_d`, `ico_avatarCloset_h`, `ico_balance_d`, `ico_balance_h`, `ico_balance_indicator`, `ico_browse`, `ico_browseSmall_d`, `ico_browseSmall_h`, `ico_btn_check`, `ico_btn_cross_d`, `ico_btn_cross_h`, `ico_btn_load_d`, `ico_btn_load_h`, `ico_buffed`, `ico_campStash_d`, `ico_campStash_h`, `ico_camp_d`, `ico_camp_disabled`, `ico_camp_h`, `ico_cancel`, `ico_cancel_h`, `ico_cast_roll`, `ico_cast_saving`, `ico_class`, `ico_classAction`, `ico_classCantrip`, `ico_close_d`, `ico_close_h`, `ico_combatlog_d`, `ico_combatlog_h`, `ico_combatlog_h_1`, `ico_concentration`, `ico_concertina`, `ico_d10`, `ico_d12`, `ico_d20`, `ico_d20_small`, `ico_d4`, `ico_d6`, `ico_d8`, `ico_dead`, `ico_debuffed`, `ico_died`, `ico_disadvantage`, `ico_dmg_acid`, `ico_dmg_blunt`, `ico_dmg_cold`, `ico_dmg_fire`, `ico_dmg_force`, `ico_dmg_lightning`, `ico_dmg_magic`, `ico_dmg_necrotic`, `ico_dmg_piercing`, `ico_dmg_poison`, `ico_dmg_psychic`, `ico_dmg_radiant`, `ico_dmg_slashing`, `ico_dmg_spell`, `ico_dmg_thunder`, `ico_downArrow_h`, `ico_downed`, `ico_duration`, `ico_edit_d`, `ico_edit_h`, `ico_equipment_d`, `ico_equipment_h`, `ico_exclamation_01`, `ico_exclamation_02`, `ico_exit_d`, `ico_exit_h`, `ico_exit_HL`, `ico_expertise`, `ico_extraHP`, `ico_filter`, `ico_flee`, `ico_galeConsumeTT`, `ico_gold`, `ico_healing`, `ico_heavyWeight`, `ico_host`, `ico_identity_d`, `ico_identity_h`, `ico_identity_p`, `ico_illithid`, `ico_illithid_active_d`, `ico_imbalance_indicator`, `ico_initiative`, `ico_inventory_d`, `ico_inventory_disabled`, `ico_inventory_h`, `ico_inventory_p`, `ico_kick`, `ico_knownSpells_lvl_01`, `ico_knownSpells_lvl_02`, `ico_knownSpells_lvl_03`, `ico_knownSpells_lvl_04`, `ico_knownSpells_lvl_05`, `ico_knownSpells_lvl_06`, `ico_knownSpells_lvl_07`, `ico_knownSpells_lvl_08`, `ico_knownSpells_lvl_09`, `ico_lan_h`, `ico_learnSpells_d`, `ico_learnSpells_disabled`, `ico_learnSpells_h`, `ico_learnSpells_p`, `ico_levelUp_d`, `ico_levelUp_h`, `ico_lightWeight`, `ico_loading`, `ico_locked`, `ico_lock_active_off_d`, `ico_lock_active_on_d`, `ico_lock_disabled_d`, `ico_lock_disabled_h`, `ico_lock_enabled_d`, `ico_lock_enabled_h`, `ico_lock_inactive_off_d`, `ico_lock_inactive_on_d`, `ico_longRest_d`, `ico_longRest_disabled`, `ico_longRest_h`, `ico_magicalProperties`, `ico_map_d`, `ico_map_h`, `ico_melee`, `ico_menu_d`, `ico_menu_h`, `ico_min_d`, `ico_min_h`, `ico_mirror_d`, `ico_mirror_h`, `ico_mode_combat`, `ico_mode_dialogue`, `ico_mode_FTB`, `ico_mode_trade`, `ico_online_h`, `ico_party_d`, `ico_party_h`, `ico_plus_d`, `ico_plus_h`, `ico_popup_d`, `ico_popup_h`, `ico_portal`, `ico_preparedList`, `ico_proficiency`, `ico_prof_armour`, `ico_prof_martial`, `ico_prof_music`, `ico_prof_simple`, `ico_race`, `ico_race_h`, `ico_randomize_d`, `ico_randomize_h`, `ico_ranged`, `ico_reset_d`, `ico_resistance_acid`, `ico_resistance_blunt`, `ico_resistance_cold`, `ico_resistance_fire`, `ico_resistance_force`, `ico_resistance_lightning`, `ico_resistance_necrotic`, `ico_resistance_piercing`, `ico_resistance_poison`, `ico_resistance_psychic`, `ico_resistance_radiant`, `ico_resistance_slashing`, `ico_resistance_spell`, `ico_resistance_thunder`, `ico_resource_inspirationPoint`, `ico_resource_inspirationPoint_tile`, `ico_reward`, `ico_rotate_d`, `ico_rotate_h`, `ico_search`, `ico_secret`, `ico_secret_h`, `ico_skills`, `ico_sorcerer`, `ico_sort`, `ico_spellAttackBonus`, `ico_spellSaveDC`, `ico_spells_active_d`, `ico_tab_all`, `ico_tab_all_active`, `ico_tab_buyback`, `ico_tab_buyback_active`, `ico_tab_EQ`, `ico_tab_EQ_active`, `ico_tab_wares`, `ico_tab_wares_active`, `ICO_TadpoleGold`, `ico_tick_active_d`, `ico_tick_active_h`, `ico_tick_d`, `ico_tick_disabled`, `ico_tick_h`, `ico_tick_inactive_d`, `ico_trader_d`, `ico_trader_h`, `ico_trade_d`, `ico_trade_h`, `ico_visibility_d`, `ico_visibility_h`, `ico_visibility_none_d`, `ico_visibility_none_h`, `ico_war`, `ico_zoomIn_d`, `ico_zoomIn_h`, `ico_zoomOut_d`, `ico_zoomOut_h`, `input_dropDownArrow_d`, `input_dropDownArrow_h`, `input_dropUpArrow_d`, `input_dropUpArrow_h`, `input_slider_arrowL_d`, `input_slider_arrowL_h`, `input_slider_arrowR_d`, `input_slider_arrowR_h`, `levelUp_exclamation_h1`, `levelUp_exclamation_h2`, `levelUp_hp_h1`, `levelUp_hp_h2`, `levelUp_sideArrow_h1`, `levelUp_sideArrow_h2`, `num_01`, `num_02`, `num_03`, `num_04`, `num_05`, `num_06`, `num_07`, `num_08`, `num_09`, `num_10`, `panner_down_d`, `panner_down_disabled`, `panner_down_h`, `panner_left_d`, `panner_left_disabled`, `panner_left_h`, `panner_right_d`, `panner_right_disabled`, `panner_right_h`, `panner_up_d`, `panner_up_disabled`, `panner_up_h`, `passiveRollIndicator_d20`, `popin_closeIco_d`, `popin_closeIco_h`, `popin_closeIco_p`, `proficient_ability`, `scroll_down_d`, `scroll_down_disabled`, `scroll_down_h`, `scroll_h_down_d`, `scroll_h_down_disabled`, `scroll_h_down_h`, `scroll_h_up_d`, `scroll_h_up_disabled`, `scroll_h_up_h`, `scroll_up_d`, `scroll_up_disabled`, `scroll_up_h`, `talkNotice_d`, `talkNotice_h`, `toggle_down_d`, `toggle_down_h`, `tutorial_warning_red`, `tutorial_warning_yellow`, `vendorAttitude_01`, `vendorAttitude_02`, `vendorAttitude_03`, `vendorAttitude_04`

</details>

<details>
<summary><code>UIBasic_128-144</code> icon names</summary>

`ap_d`, `avatar_crown`, `bap_d`, `controlPassive_bg`, `control_bg`, `damagePassive_bg`, `debuffPassive_bg`, `fireDamagePassive_bg`, `fireDamage_bg`, `heaingPassive_bg`, `heal_bg`, `ico_campFire_active`, `ico_campFire_inactive`, `ico_classRes_arcaneRecovery_d`, `ico_classRes_channelDivinity_d`, `ico_classRes_channelOath`, `ico_classRes_FungalInfestationCharge`, `ico_classRes_inspiration`, `ico_classRes_ki`, `ico_classRes_LayOnHands`, `ico_classRes_luck`, `ico_classRes_NaturalRecovery`, `ico_classRes_rage`, `ico_classRes_sorc_d`, `ico_classRes_superiorityDice_d`, `ico_classRes_tidesOfChaos_d`, `ico_classRes_warPriest`, `ico_classRes_wildshape`, `ico_mini_spellSlot`, `ico_mini_spellSlot_reaction_d`, `ico_mini_spellSlot_warlock`, `ico_speed`, `lightening_bg`, `metaMagic_bg`, `monster_bg`, `necroDamagePassive_bg`, `nonElementalResistancePassive_bg`, `radiance_bg`, `spell_bg`, `summon_bg`, `tadpole_bg`, `utilityPassive_bg`, `utility_bg`, `weaponAction_bg`, `weaponBonusAction_bg`, `weaponDamagePassive_bg`

</details>

<details>
<summary><code>UIOrigin_Portraits</code> icon names</summary>

`EC_Portrait_Astarion`, `EC_Portrait_Gale`, `EC_Portrait_Generic`, `EC_Portrait_Halsin`, `EC_Portrait_Jaheira`, `EC_Portrait_Karlach`, `EC_Portrait_Laezel`, `EC_Portrait_Minsc`, `EC_Portrait_Minthara`, `EC_Portrait_ShadowHeart`, `EC_Portrait_Wyll`

</details>

## Notification API

MCM's Notification API allows mods to create customizable notifications within the client context, provided that MCM is installed. Notifications can be tailored with specific titles, messages, durations, and visibility preferences.

### Features

- **Available in client context**: Notifications work within the client context, so they can be used in the main menu too, unlike the server-side Osiris message boxes.
- **Custom title and message**: Define the title and content of the notification.
- **Display preferences**: Configure notifications to show for a certain duration, only once, etc.
- **Custom buttons**: Add buttons with associated callback functions for user interaction.

### Example usage

`NotificationManager` is added to all mods' global tables if MCM is loaded.
To display a success notification with default options and a custom 'Log' button, use the following code in the client context:

```lua
NotificationManager.ShowSuccess('notification_id', 'Test Title', 'This is a test success message', {
  duration = nil, -- Duration can be set to nil for default behavior
  dontShowAgainButton = true, -- Option to show a button to prevent future notifications
  dontShowAgainButtonCountdownInSec = 5, -- Countdown for the 'don't show again' button
  displayOnceOnly = false, -- Set to true to show the notification only once
  buttons = {["Log"] = function() P("Log button clicked") end } -- Custom button with callback on click
})
```

The `options` table (fourth param) is optional.
Analogous functions are available for other severity levels (e.g., `NotificationManager.ShowError`, `NotificationManager.ShowWarning`, `NotificationManager.ShowInfo`).

## MCM (1.23) integration showcase/demo

The demo below showcases the different types of config options that can be used (almost all of them as of v1.23). The demo also shows how to insert custom UI elements into the menu, how to listen and react to MCM events, and how to register callbacks for keybinding actions.

[MCM Demo 1.23.zip](/tutorials/frameworks/mcm/mcm_demo_1.23.zip)

## Hide and show mod entries

Hidden mods stay active. Their settings still apply, their keybindings keep working, and the Hotkeys page still lists their keybindings. MCM's own entry cannot be hidden: it stays pinned and first in the main list. Tools such as Hotkeys have no Hide action.

MCM saves your choices automatically for your local installation. They stay the same across gameplay profiles and do not sync with multiplayer hosts or other players. To copy your mod-list visibility to another installation, see [Share mod-list visibility](#share-mod-list-visibility).

## Organize the mod list

Right-click a mod and choose **Move to folder** to move it to a folder, create a new folder, or return it to the main list. Right-click a folder to rename or delete it. Deleting a folder returns its mods to the main list.

Right-click a mod or folder to pin or unpin it. Pinned entries appear first in their group, including custom folders and Hidden mods. Drag an entry onto a pinned or unpinned entry in the same group to adopt that entry's pin state and reorder it. Moving a mod to another group preserves its pin state. While dragging a mod out of a folder or Hidden mods, a **Main list** destination appears below that group. Right-click blank sidebar space to create a folder.

Choose the list order in MCM's **Sidebar** tab, under **Mod list**. One order applies inside the main list, custom folders, and Hidden mods:

- **Alphabetical** is the default.
- **Manual** uses your saved positions, then names for entries without a position. Each group keeps its own saved order.
- **Recently used** puts the latest opened mods first. **Frequently used** puts the most opened mods first. Mods you never opened follow, by name. A folder ranks by its visible mods: its latest opening for Recently used, and the sum of openings for Frequently used.

Pinned entries stay first, MCM stays first among them, and Hidden mods stay last. **Folders first** groups folders above loose mods in each pin section of the main list; turning it off restores the order. Automatic orders do not change your saved manual order. If you drag an entry within its group while an automatic order is active, the current order of every group is saved and the list switches to **Manual**. If **Folders first** would hide where you dropped a folder or mod in the main list, MCM turns **Folders first** off. Moving a mod to another group, pinning, hiding, and showing do not change the selected order.

MCM saves the layout in `MCM_state.json` on the client. It stays local and does not sync with other players. This can be shipped with collections; see [Share mod-list visibility](#share-mod-list-visibility). MCM saves the selected order and usage history separately in `MCM_mod_list_preferences.json`, in the same folder. Do not ship that file, it holds personal history.

## Share mod-list visibility

Collection curators can set mod-list visibility with [Hide and Show](#hide-and-show-mod-entries), then copy the saved `MCM_state.json` into their distribution files. MCM saves this exact file automatically; no export step is needed. Mod authors can use the same process to share mod-list visibility, or set their own entry's [blueprint default](#hiddenfromlist-default-mod-list-visibility).

The file lives in MCM's own settings directory:

```text
%LOCALAPPDATA%\Larian Studios\Baldur's Gate 3\Script Extender\BG3MCM\Profiles\Default\BG3MCM\MCM_state.json
```

Install the file at that same path on the receiving installation. Ship the saved file to this Store directory; MCM does not load `MCM_state.json` from individual mod paks or merge files by load order. The `Default` path segment is fixed, even when another gameplay profile is active (WIP). This is local, installation-wide UI state, independent of gameplay profiles and multiplayer synchronization.

The document uses this shape, with each mod's UUID as a key under `UI.Mods`:

```json
{
  "UI": {
    "Mods": {
      "01234567-89ab-cdef-0123-456789abcdef": {
        "HiddenFromList": true
      }
    }
  }
}
```

In `UI.Mods`, `HiddenFromList: true` saves Hide and `false` saves Show. An absent choice follows the author's default, then visible if no default exists. MCM stores explicit choices here; reading author defaults does not save them as choices. The document also stores folder, pinning, and order choices.

Choose an entry for each mod based on what you want:

| Goal | Entry in `UI.Mods` |
| --- | --- |
| Hide the mod | `"HiddenFromList": true` |
| Show the mod, even if its author hides it by default | `"HiddenFromList": false` |
| Follow the author's default, including future changes to it | Omit `HiddenFromList` |

When you select Show in MCM, MCM saves `false`, so the saved file also overrides author defaults. Before you ship the file, remove the `HiddenFromList` field for each mod whose author visibility default you want to keep; preserve any other choices for that mod.

The recipient can change the visibility through MCM. Choices supplied by a collection act as explicit player choices, so they take precedence over blueprint defaults. **A distribution update that replaces this file also replaces the player's changes.** If this is too limiting, please share your feedback.

If `MCM_state.json` cannot be parsed, or its fields have the wrong types, MCM keeps the file unchanged. Entries then follow their author defaults, and MCM shows a warning when a change cannot be saved. Repair or delete the file, then reload.

## Closing words

I hope this documentation has provided you with a clear understanding of how to integrate MCM into your mod. If you have any suggestions or encountered any points of confusion or errors, no matter how small or mundane, please let me know [on the Nexus page](https://www.nexusmods.com/baldursgate3/mods/9162) or on Discord ([BG3MC](https://discord.com/invite/bg3mods)). I'm keen on ensuring MCM has excellent design and documentation. I also hope MCM enhances not only your development experience but provides a better experience for your users too!

I'd like to thank the community again for their support and feedback, as well as the mod authors who have integrated MCM into their mods. It's been awesome to see what you've been building with it so far.
