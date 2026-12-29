# /ow-doc

> **เขียน/แก้/review vault doc** — PRD, SRS, Tech, ADR, Feature, Function, Role, Flow, Phase, TestPlan, Reference, Submodule

[← กลับ usage/README](./README.md) · [Full spec: `.ow/commands/ow-doc.md`](../.ow/commands/ow-doc.md)

## เมื่อไหร่ใช้

- เติม section ที่ขาดใน PRD/SRS (หลัง `/ow-new` import หรือ `/ow-verify` flag underspec)
- เขียน Feature spec ใหม่ (FEAT-*) หรือ Function spec (FN-*)
- บันทึก architecture decision (ADR)
- สร้าง Role/Flow/Phase ใหม่
- Review doc ที่มีอยู่ — ดู gaps + link integrity (ไม่แก้)

## Quick start

```
/ow-doc PRD CheckoutFlow
```

หรือ interactive:
```
/ow-doc
→ ถาม type (PRD/SRS/Tech/ADR/Feature/Function/Role/Flow/Phase/TestPlan/Reference)
→ ถามชื่อ + scope
→ copy template + ถาม batch 3-5 คำถาม
```

## รูปแบบเต็ม

```
/ow-doc                              # interactive
/ow-doc <type> <name>                # /ow-doc PRD CheckoutFlow
/ow-doc --edit <path>                # แก้ไฟล์ที่มีอยู่
/ow-doc --review <path>              # review only — ไม่แก้
/ow-doc --inventory [path...]        # เอกสารเดิมที่ไม่มี note ใดอ้างถึง — รายงานอย่างเดียว
/ow-doc --stale [note...]            # note ที่ต้นทางเปลี่ยนหรือหาย — รายงานอย่างเดียว
```

| Flag | Default | ใช้สำหรับ |
|---|---|---|
| `--edit <path>` | n/a | edit specific section (ถาม section ไหน) |
| `--review <path>` | n/a | gap analysis + link check (read-only) |
| `--inventory [path...]` | ทั้ง repo | หาเอกสารเดิมที่ vault ยังไม่อ้างถึง (ไม่ import ให้) |
| `--stale [note...]` | ทุก spec note | เทียบ `derived_from` กับ git ว่าเปลี่ยนหลัง `verified_at` ไหม |

## Type → folder mapping

| Type | Folder | Template |
|---|---|---|
| `PRD` | `10-PRD/PRD-<slug>.md` | `prd.md` |
| `SRS` | `10-PRD/SRS-<slug>.md` | `srs.md` |
| `SRS-module` | `10-PRD/SRS-<slug>-<module>.md` | `srs-module.md` |
| `Tech` | `70-Reference/REF-Architecture.md` | `tech-spec.md` |
| `ADR` | `70-Reference/ADR/ADR-NNNN-<slug>.md` | `adr.md` |
| `Feature` | `20-Features/FEAT-<slug>.md` | `feature.md` |
| `Function` | `40-Functions/<area>/FN-<slug>.md` | `function.md` |
| `Calculation` | `70-Reference/Calculations/CALC-<slug>.md` | `calculation.md` |
| `Role` | `30-Roles/<platform>/<role>.md` | `role.md` |
| `Flow` | `60-Flows/FLOW-<slug>.md` | `flow.md` |
| `Phase` | `50-Phases/PHASE-<n>-<slug>.md` | `phase.md` |
| `TestPlan` | `90-TestPlan/TP-<slug>.md` | `test-plan.md` |
| `Reference` | `70-Reference/REF-<slug>.md` | `tech-spec.md` (ไม่มี `reference.md` ในชุดที่ ship) |
| `Submodule` | `70-Reference/REF-Submodule-<name>.md` (`/` ในชื่อเขียนเป็น `-`) | `submodule.md` |

Template lookup: `templates/<n>.md` > `.ow/templates/<n>.md`

## Project ที่มีหลาย submodule

ใช้เมื่อ `.ow.yml` มี `submodules` project repo เดียวข้ามหัวข้อนี้ได้

- Feature / Function / Flow / Calculation มี `submodules: [web, api]` = submodule ที่มี code ของ doc นั้น (`[]` = ไม่มี code ใน submodule ใด, ค่าว่าง = ยังไม่ได้กรอก)
- `/ow-doc submodule <name>` สร้าง `70-Reference/REF-Submodule-<name>.md`
- `00-Index/MOC-Submodule-<name>.md` เป็นไฟล์ generate ห้ามแก้มือ

เติมค่าให้ doc เดิมหลัง upgrade:

```bash
bash scripts/ow-vault-submodules.sh --suggest          # ดูข้อเสนอ ไม่เขียนไฟล์
bash scripts/ow-vault-submodules.sh --suggest --write  # เติมเฉพาะ doc ที่ยังไม่มีค่า
git diff                                               # ตรวจก่อนเก็บ: เดาจาก path ที่ doc อ้าง จึงอาจเกิน
bash scripts/ow-vault-submodules.sh --moc
```

## ขั้นตอนภายใน (Phase summary)

1. **Phase 0** — เลือก type
2. **Phase 1** — Determine action (create / edit / review)
3. **Phase 2** — Read context (template + related docs + IMPLEMENTATION-STATUS + folder patterns)
4. **Phase 3** — Create/Edit/Review (batch 3-5 คำถาม + show diff ก่อน save)
5. **Phase 4** — Update MOC + link graph (`MOC-*.md`, IMPLEMENTATION-STATUS, wikilinks)
6. **Phase 5** — Design system bind (Function/Feature ที่มี UI → "UI Components Used" section)

## Output ที่ได้

- New file ใน folder ที่ถูกต้อง (frontmatter ครบ: `status: draft`, `date`, `version`, `authors`)
- MOC updates (`00-Index/MOC-PRD.md`, `MOC-Features.md`, etc.)
- IMPLEMENTATION-STATUS update (ถ้า status เปลี่ยน)

## Workflow ที่นิยม

ตัวอย่าง 1: เติม PRD ที่ import มาแบบ partial
```
1. /ow-new --import customer-prd.md       ← gap analysis ระบุขาด Goals, Personas
2. /ow-doc --edit docs/obsidian-vault/10-PRD/PRD-<slug>.md
   → ถาม section ไหนจะแก้
   → เติม Goals + Personas
```

ตัวอย่าง 2: บันทึก ADR
```
/ow-doc ADR use-graphql-instead-of-rest
  → สร้าง docs/obsidian-vault/70-Reference/ADR/ADR-0003-use-graphql-instead-of-rest.md
  → ถาม: Context, Decision, Consequences, Alternatives
```

ตัวอย่าง 3: review เก่า
```
/ow-doc --review docs/obsidian-vault/20-Features/FEAT-Checkout.md
  → list missing sections + dependency check
  → ไม่แก้ — แค่ report
```

ตัวอย่าง 4: project ใหญ่ที่มีเอกสารเดิมอยู่แล้ว
```
/ow-doc --inventory docs/specs    ← เอกสารไหนยังไม่มี note อ้างถึง
/ow-doc --stale                   ← note ไหนต้องตรวจซ้ำเพราะต้นทางเปลี่ยน
```

note ที่จะให้ `--stale` ตรวจ ใส่ frontmatter นี้ (ไม่บังคับ):
```yaml
derived_from:
  - docs/specs/api-specification.md
verified_at: 2026-12-28
verified_against: code   # code | runtime | doc
```

## Gotchas / ข้อควรระวัง

- ⚠️ แก้ `verified_at` เฉพาะเมื่อตรวจกับต้นทางจริงแล้ว ไม่ใช่ทุกครั้งที่แก้ไฟล์ · `--stale` ละเอียดระดับวัน จึงไม่เห็นการเปลี่ยนหลังตรวจในวันเดียวกัน
- 🚫 **ห้ามเล่าการแก้ในเอกสาร vault** — "เดิม X → ใหม่ Y" / หัวข้อ `## Changelog` ให้ทับด้วยค่าปัจจุบันแทน · before/after อยู่ใน plan (`80-ImplementPlan`) หรือ fix-log (`85-FixLog`) · `/ow-secure` Phase 2.6 บล็อกให้
- 🚫 ห้ามแต่ง stakeholder name, business rule, requirement ที่ user ไม่ได้ระบุ
- 🚫 ห้าม overwrite section ที่ user เขียนเองโดยไม่ confirm
- 🚫 ห้าม bump version ใน frontmatter โดยไม่ confirm (รักษา version control)
- ⚠️ Wikilink graph: ทุก `[[link]]` ต้องชี้ไปไฟล์จริง — Phase 4 ตรวจ broken links
- 💡 Edit mode แสดง diff ก่อน save — preserve frontmatter ที่ไม่เกี่ยว
- 💡 Review mode = read-only — output report ในแชต, ไม่แก้ไฟล์

## Related

- ก่อน `/ow-doc`: [/ow-new](./ow-new.md) (สร้าง PRD/SRS skeleton), [/ow-verify](./ow-verify.md) (flag underspec)
- หลัง `/ow-doc`: [/ow-plan](./ow-plan.md) (ใช้ doc เป็น context)
- DS-related: [/ow-design](./ow-design.md)
- Vault structure: ดู [`README.md`](../README.md) section "โครงสร้าง"
- Templates: [`../.ow/templates/`](../.ow/templates/) — override ของ project = `templates/` ที่ root

## FAQ

**Q: ถ้า template ไม่มีใน `templates/` ใช้อันไหน?**
A: Fallback `.ow/templates/<n>.md` (read-only) — ถ้าอยาก customize → copy ไป `templates/<n>.md` แล้วแก้

**Q: ADR เป็น immutable หรือเปล่า?**
A: ใช่ — ADR ที่ accepted แล้วไม่แก้ ถ้าเปลี่ยน decision → สร้าง ADR ใหม่ที่ supersedes ของเดิม

**Q: review mode ใช้แทน `/ow-verify` ได้ไหม?**
A: คนละ scope — review ตรวจ doc เดียว vs template; analyze cross-artifact (coverage table) — ใช้คู่กัน
