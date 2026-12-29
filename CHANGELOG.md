# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/2.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- `ExecutionMap.start` starts line coverage and answers a recorder. Its `track` credits a labeled block of code with the lines it executes, `outside` credits what runs between blocks, and `finish` answers the map.
- `ExecutionMap#at` answers which blocks executed a line, one-line methods included. `#contexts` and `#paths` list the blocks and the files.
- `ExecutionMap#to_h`, `.from_hash`, and `#absorb` save a map, restore it, and merge the maps of several processes. `#bitmaps` answers one file's part of the saved form.
- Type signatures for RBS and Steep.
