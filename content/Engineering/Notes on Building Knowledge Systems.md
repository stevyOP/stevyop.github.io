---
title: Notes on Building Knowledge Systems
description: Practical design principles for durable personal knowledge workflows.
tags:
  - engineering
  - knowledge-management
  - tools
---

A personal knowledge system is most useful when it minimizes friction at capture time and remains durable over years.

## Desirable Properties

### Plain-text durability
Storing notes as standard Markdown files ensures that the archive remains readable, searchable, and portable regardless of which editor or static-site generator is used in the future.

### Explicit publication boundaries
Separating `Public/` and `Private/` directories at the filesystem level makes publication boundaries obvious and auditable. A deterministic publishing script can copy only `Public/`, validate the build locally, and keep private material completely outside version control.

### Local-first editing, static delivery
Writing locally in Obsidian and compiling to static HTML with Quartz provides fast navigation, full-text search, backlinks, and graph exploration without requiring a backend database.

```text
Obsidian Vault (Stevy Garden)
├── Public/   ──(publish.ps1)──▶  Quartz content/  ──▶  GitHub Pages
└── Private/  (never copied, never committed)
```

## Related Notes

- [[On Digital Gardens]]
- [[Digital Garden Setup]]
- [[Reading and Inquiry Framework]]
