---
tags: [type/status]
last_updated: 2026-05-20
project: library-book-tracker
phase_current: 1
---

# Implementation Status — Library Book Tracker

> กระดานบอกสถานะ ไม่ใช่ log: เก็บเฉพาะสิ่งที่จริงตอนนี้ เพดาน 150 บรรทัด และ 16 KB
> เรื่องที่จบหรือยกเลิกแล้วให้ลบบรรทัดทิ้ง เหตุผลและประวัติอยู่ในแผนงาน fix-log หรือ ADR

## Now

- Phase: Phase 1 — MVP (target: 2026-06-30)

## Features

| Feature | Status | Plan |
|---|---|---|
| [[FEAT-Checkout]] | in-progress | [[2026-05-20-1015-checkout-api]] |
| [[FEAT-Returns]] | planning | — |
| [[FEAT-MemberSearch]] | done | [[2026-05-18-0930-member-search]] |

## Open and blocked

- Race condition ตอน checkout พร้อมกัน: แก้ด้วย optimistic locking ตามแผน — [[2026-05-20-1015-checkout-api]]
- ข้อมูลสมาชิกกับ PDPA: รอฝ่ายกฎหมายตรวจ
- ยังไม่มีเอกสาร role ของ Member (อ่านอย่างเดียวผ่าน portal)

## Next

- 2026-05-25: ฟีเจอร์ Checkout เสร็จ
- 2026-06-01: เริ่มฟีเจอร์ Returns
- 2026-06-30: จบ Phase 1 แล้วรัน /ow-verify --feature Phase1
