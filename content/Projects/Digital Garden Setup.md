---
title: Digital Garden Setup
description: Architecture and publishing workflow for Stevy's Digital Garden.
tags:
  - projects
  - engineering
  - quartz
---

This project documents the setup of **Stevy's Digital Garden** using Obsidian, Quartz 5, and GitHub Pages.

## Publishing Pipeline

![[garden-workflow.svg]]

## Key Components

- **Authoring**: Local Markdown vault in Obsidian (`Stevy Garden`), split into `Public/` and `Private/`.
- **Synchronization**: A local PowerShell script (`publish.ps1`) mirrors only `Public/` into Quartz's `content/` directory and verifies that no private content is included.
- **Static Site Generation**: Quartz 5 builds the Markdown files into static HTML with search, backlinks, graph view, table of contents, and tag indexes.
- **Deployment**: GitHub Actions builds and publishes the site to GitHub Pages automatically on pushes to the `v5` branch.

## Related Notes

- [[Notes on Building Knowledge Systems]]
- [[On Digital Gardens]]
- [[About]]
