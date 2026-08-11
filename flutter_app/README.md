# JobScout MY

A Flutter Windows desktop app that finds developer jobs listed today on
JobStreet Malaysia.

## What it does

- Searches the selected developer-role keywords and an optional location.
- Keeps listings that match today's Malaysia date.
- Supports strict or broad title matching and 100, 200, or 300 total results.
- Shows 100 results per page with local filtering and work-arrangement filters.
- Opens the original JobStreet listing and exports the displayed jobs to CSV.

## Build

Run `flutter build windows --release`, then compile
`installer/jobscout_my.iss` with Inno Setup to create the installer.

The scraper uses JobStreet's public search pages. If JobStreet changes its page
format or access rules, the parsing logic may need to be updated.
