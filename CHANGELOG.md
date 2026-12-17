# Changelog

## [Unreleased]

## [0.2.1] - 2026-12-17

### Fixed
- The icon of the "Stop repeating" link is visible on Redmine 7.0.

## [0.2.0] - 2026-10-14

### Added
- Close notice in the issue edit form: when a closed status is chosen, shows the rule and the next due date, with a "Stop repeating" checkbox.
- Setting `terminating_status_ids`: closing with one of these statuses (default: Rejected) ends the recurrence instead of generating.
- "Stop repeating" link on the issue page (POST endpoint, CSRF, edit permission) with a journal note.
- Badge next to the issue subject showing the rule, or a link to the next occurrence on a closed one.

## [0.1.0] - 2026-10-14

### Added
- Repeat rule on issues (daily, weekdays, weekly, monthly, yearly, custom); next occurrence is created when the issue is closed.
- First due date added to a dated-less recurring issue re-anchors the rhythm.
