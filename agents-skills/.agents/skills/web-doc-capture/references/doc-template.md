# Web Capture Documentation Template

Use this structure when writing `$OUT_DIR/README.md` after capturing screens and flows with `agent-browser`:

```markdown
# <Application / Portal Name> — Screen & Flow Documentation

- **Base URL:** `<url>`
- **Captured on:** `<YYYY-MM-DD>`
- **Scope:** `<modules / flows covered>`
- **Notes / Prerequisites:** `<auth role, viewport, test environment>`

## Route & Screen Inventory

| # | Screen | Route / URL | Purpose | Screenshot |
| :-: | :--- | :--- | :--- | :--- |
| 01 | `<Screen Name>` | `/path` | `<One-line purpose>` | [01-screen](screenshots/01-screen.png) |

---

## 01. <Screen Name>

- **Route:** `/path`
- **Entry points:** `<How the user arrives here>`
- **Primary actions:** `<Buttons, shortcuts, exports, navigation>`

![<Screen Name>](screenshots/01-screen.png)

*(Optional: include `screenshots/01-screen-annotated.png` when referencing numbered UI elements `[1]`, `[2]`, ...)*

### Key UI Elements & Actions

| Ref / Area | Control | Type | Behavior / Destination |
| :--- | :--- | :--- | :--- |
| `[1]` | `<Label>` | Button / Link / Tab | `<What happens on click>` |

### Form Specification *(omit section if screen has no form)*

| Field Label | Input Type | Required | Options / Format | Validation / Notes |
| :--- | :--- | :-: | :--- | :--- |
| `<Field>` | text / select / date / checkbox | Yes / No | `<Allowed values>` | `<Observed rules or errors>` |

### Extracted Data / Notes

- `<Key domain rules, computed states, empty states, or edge cases observed>`

---

## End-to-End Flows

### <Flow Name>

1. Navigate to `<Screen A>` and click `<Action>`.
2. Fill `<Required fields>` and confirm `<Expected feedback>`.
3. Verify resulting state on `<Screen B>`.

## Open Questions & Gaps

- `<Screens skipped due to permissions, dynamic states not triggered, or unclear behavior>`
```
