# JobScout MY

A Flutter Windows desktop app that finds recent developer jobs on JobStreet
Malaysia.

## What it does

- Searches the selected developer-role keywords and an optional location.
- Keeps listings posted within the latest 3 days and sorts exact timestamps
  newest first.
- Shows a live relative age such as "A few seconds ago" or "12 minutes ago",
  together with the Malaysia date and time.
- Supports strict or broad title matching and 100, 200, or 300 total results.
- Shows 100 results per page with local filtering and work-arrangement filters.
- Opens the original JobStreet listing and exports the displayed jobs to CSV.

## Build

Run `flutter build windows --release`, then compile
`installer/jobscout_my.iss` with Inno Setup to create the installer.

The scraper uses JobStreet's public search pages. If JobStreet changes its page
format or access rules, the parsing logic may need to be updated.
