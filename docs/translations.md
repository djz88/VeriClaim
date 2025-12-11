# Translation and Localization Guide

This document outlines how to manage and add new languages to the VeriClaim application.

## Overview

The VeriClaim application is configured to support internationalization (i18n) and localization (l10n) using Django's built-in capabilities. The project ships with pre-translated `.po` files for the supported languages. These files are located in `_deploy/src/locale`.

During the build process, these pre-translated files are copied to the application's `locale` directory and then compiled into `.mo` files.

## Supported Languages

The currently supported languages are defined in `_deploy/src/create_settings.py` within the `LANGUAGES` setting. By default, these include:

*   English (`en`)
*   Spanish (`es`)
*   German (`de`)
*   Czech (`cs`)

## How to Add a New Language

To add support for a new language (e.g., French - `fr`), follow these steps:

1.  **Update `LANGUAGES` setting:**
    Edit the `_deploy/src/create_settings.py` file and add the new language to the `LANGUAGES` list.

    ```python
    # In _deploy/src/create_settings.py
    # ...
    LANGUAGES = [
        ('en', 'English'),
        ('es', 'Spanish'),
        ('de', 'German'),
        ('cs', 'Czech'),
        ('fr', 'French'), # Add your new language here
    ]
    # ...
    ```

2.  **Add a new `.po` file:**
    Create a new directory structure and `.po` file for your language inside `_deploy/src/locale`. For French, you would create: `_deploy/src/locale/fr/LC_MESSAGES/django.po`.

3.  **Translate the strings:**
    You need to populate the new `django.po` file. The easiest way to get all the translatable strings (`msgid`s) is to run `makemessages` on the generated application. You can do this by temporarily modifying `_deploy/scripts/setup.sh`. Comment out the `cp -r "$DEPLOY_SRC_DIR/locale/." "locale/"` line and add a `makemessages` loop. After running `setup.sh`, a new `.po` file will be generated in `factchecking_tool/locale/fr/LC_MESSAGES/django.po`. Copy this file to `_deploy/src/locale/fr/LC_MESSAGES/django.po`, translate the `msgstr` values, and revert your changes to `setup.sh`.

4.  **Re-run the Setup Script:**
    Execute the main setup script. This will copy your new translated `.po` file and compile it.

    ```bash
    ./_deploy/scripts/setup.sh run
    ```

## Updating Existing Translations

To update or add translations for an existing language:

1.  Edit the corresponding `.po` file in `_deploy/src/locale`.
2.  If you have added new translatable strings to the source code, you will need to update the `.po` files to include the new `msgid`s. Follow step 3 from the "How to Add a New Language" section to regenerate the `.po` file with the new strings.
3.  Re-run the setup script to compile the updated translations.

    ```bash
    ./_deploy/scripts/setup.sh run
    ```