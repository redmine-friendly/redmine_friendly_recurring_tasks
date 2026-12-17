<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/redmine-friendly/brand/main/assets/logos/logo-dark.svg">
  <img alt="Redmine Friendly" src="https://raw.githubusercontent.com/redmine-friendly/brand/main/assets/logos/logo-light.svg" width="260">
</picture>

# Redmine Friendly Recurring Tasks

Recurring issues for Redmine 6 and 7: closing an issue creates the next occurrence with a shifted due date.

[![Release](https://img.shields.io/github/v/release/redmine-friendly/redmine_friendly_recurring_tasks?color=C93630)](https://github.com/redmine-friendly/redmine_friendly_recurring_tasks/releases/latest)
![Redmine 6.0, 6.1 and 7.0](https://img.shields.io/badge/Redmine-6.0%20%7C%206.1%20%7C%207.0-142B49)
[![License: GPL-2.0](https://img.shields.io/github/license/redmine-friendly/redmine_friendly_recurring_tasks?color=52647A)](LICENSE)

**[Documentation](https://redmine-friendly.github.io/recurring-tasks/)**: installation, usage and settings with screenshots.

Set "Repeat: weekly" on an issue, and when the issue is closed the next occurrence is created automatically. There is no cron job and no scheduler: closing the issue is the trigger. It works on its own; no other plugin is required.

![Issue that repeats weekly, with the rule next to the subject and a Stop repeating link](https://raw.githubusercontent.com/redmine-friendly/redmine_friendly_recurring_tasks/main/docs/images/recurring-issue.png)

The picture uses demo data and the [Redmine Friendly Theme](https://github.com/redmine-friendly/redmine_friendly_theme).

## How it works

- The issue form gets a **Repeat** field: Do not repeat, Daily, Weekdays, Weekly, Monthly, Yearly, or Custom (every N days, weeks, months or years).
- When an issue with a rule is closed, a copy is created (without attachments and subtasks) in the tracker's default status, with the original author and a due date shifted by the rule. The rule moves to the new occurrence.
- The due date is counted from an anchor (the due date at the time the rule was set), so the rhythm does not drift when an issue is closed late; periods that have already passed are skipped. The "Weekdays" mode always takes the next working day.
- If a rule is set on an issue without a due date and the due date is filled in later for the first time, that date becomes the anchor. Moving an existing due date by hand does not change the anchor.
- While editing an issue with a rule, choosing a closed status shows a notice with the rule and the next due date, and a **Stop repeating** checkbox that closes the issue without creating another occurrence.
- Closing with a terminating status (a plugin setting, by default the closed status named Rejected) ends the recurrence instead of creating the next occurrence, and writes a note to the issue history.
- A **Stop repeating** link on the issue page ends the recurrence at any time (requires the right to edit the issue) and writes a note to the history.
- A badge next to the issue subject shows the rule; on a closed occurrence it links to its successor.
- If the next occurrence cannot be created (for example the tracker's default status is a closed one), the issue is still closed, the reason is written to the history and the rule stays. Reopen and close the issue to try again.
- The "issue added" e-mail of a new occurrence is sent in the name of the original author.
- Copying an issue or a project does not copy the rule.
- English and Czech translations.

## Requirements

- Redmine 6.0, 6.1 or 7.0; tested on 6.1.5 and 7.0.4
- PostgreSQL (tested); other databases supported by Redmine are not tested yet

No additional gems are needed.

## Download

Get the latest release zip (`redmine_friendly_recurring_tasks-X.Y.Z.zip`) from the [releases page](https://github.com/redmine-friendly/redmine_friendly_recurring_tasks/releases/latest). The zip contains the plugin directory, ready to unpack. Alternatively clone this repository; a release is a tag `vX.Y.Z`.

## Installation

1. Put the plugin into `REDMINE_ROOT/plugins/` so that the directory is named exactly `redmine_friendly_recurring_tasks`. Either unpack the release zip there, or clone the repository:

   ```sh
   cd REDMINE_ROOT/plugins
   git clone https://github.com/redmine-friendly/redmine_friendly_recurring_tasks.git
   ```

2. Run the plugin migration from `REDMINE_ROOT`:

   ```sh
   bundle exec rake redmine:plugins:migrate NAME=redmine_friendly_recurring_tasks RAILS_ENV=production
   ```

3. Restart Redmine.

## Activation

The plugin is enabled right after installation and adds no role permissions. Who may set a rule follows the standard Redmine permissions: on a new issue the right to add issues, on an existing one the right to edit it.

1. Open or create an issue and choose a value in the **Repeat** field.
2. Close the issue: the next occurrence appears with the shifted due date.

## Configuration

Administration > Plugins > Redmine Friendly Recurring Tasks > Configure:

| Setting | Default | Meaning |
|---|---|---|
| `enabled` | on | Master switch. When off, the Repeat field is hidden, its values are ignored and nothing is created on close. Saved rules stay in the database; an issue closed while the plugin is off keeps its rule, and the next occurrence is created after it is reopened and closed with the plugin on. |
| `terminating_status_ids` | closed statuses named Rejected | Closing with one of these statuses ends the recurrence. An empty selection means no status ends it. |

## Upgrade

Replace the plugin directory with the new version, run the migration command from the installation steps again and restart Redmine. Read `CHANGELOG.md` first.

## Uninstallation

1. Remove the plugin's tables (this deletes the rules and the history of occurrences; the issues stay):

   ```sh
   bundle exec rake redmine:plugins:migrate NAME=redmine_friendly_recurring_tasks VERSION=0 RAILS_ENV=production
   ```

2. Delete `plugins/redmine_friendly_recurring_tasks` and restart Redmine.

## Related projects

- [Redmine Friendly Support](https://github.com/redmine-friendly/redmine_friendly_support): with the theme, offers the repeat rule in the quick issue popup.
- [Redmine Friendly Theme](https://github.com/redmine-friendly/redmine_friendly_theme): the theme of the same family.

None of them is required: the plugin works on its own and with any theme.

## Development

Run the test suite from `REDMINE_ROOT` against a test database:

```sh
bundle exec rake redmine:plugins:test NAME=redmine_friendly_recurring_tasks RAILS_ENV=test
```

## Contributing

Bug reports and ideas are welcome in [issues](https://github.com/redmine-friendly/redmine_friendly_recurring_tasks/issues). Please read the [contributing guide](https://github.com/redmine-friendly/.github/blob/main/CONTRIBUTING.md) first.

## License

GNU General Public License v2, see `LICENSE`. Copyright notice in `NOTICE`.

---

Part of the [Redmine Friendly](https://github.com/redmine-friendly) ecosystem.
