# warztest2

## ฟีเจอร์

- Aim Assist: เปิดสวิตช์แล้วกด RMB หรือ HOLD AIM ค้าง เล็ง Head ของศัตรูใกล้กลางจอ ตรวจทีมและสิ่งกีดขวาง ปรับ radius ได้
- ESP: Highlight, ชื่อ, เลือดและระยะทาง (studs) เฉพาะตัวละครที่ client โหลดแล้ว
- GUI: สีเข้ม รองรับสัมผัส เลื่อนรายการ ลากหัวหน้าต่าง ย่อ/เปิด ปรับขนาดตามจอและปิดล้าง connections
- **No Recoil และ Auto Heal ยังไม่เชื่อมเกม** ปุ่มแสดงข้อผิดพลาดเมื่อไม่มี adapter ไม่ใช่ฟีเจอร์พร้อมใช้งาน

ยังไม่ได้ทดสอบใน WarZPVP หรือ executor จริง ระบบกล้องเฉพาะเกมอาจขัดกับ Aim Assist ได้ ภาพหน้าจอไม่สามารถบอกโครงสร้างปืนและการใช้ยาได้

## โหลด

ไฟล์หลัก: [main.lua](main.lua) | Loader: [loader.lua](loader.lua)

Repository นี้เป็น public ใช้ Loader ได้ดังนี้:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/maillys12/warztest2/main/main.lua"))()
```

ต้องใช้ client runtime ที่มี game:HttpGet และ loadstring ไม่ใช่ LocalScript ปกติใน Studio

## เชื่อมปืนและยา

ก่อนโหลด กำหนด getgenv().WarZAdapters (หรือ _G.WarZAdapters เมื่อไม่มี getgenv) เป็นตารางที่มี:

- SetNoRecoil(enabled): เชื่อม weapon controller จริง เก็บค่าต้นฉบับเมื่อเปิดและคืนค่าเมื่อปิด รวมกรณีเปลี่ยนปืน/เกิดใหม่
- Heal(): เรียก API ใช้ยาจริง ตรวจ inventory และ cooldown ของเกม callback ต้องจบการทำงาน

ต้องมี source ของ weapon controller และระบบใช้ยาหรือ API ที่เกี่ยวข้องเพื่อเขียน adapter ให้ครบ ไม่มีการเดาชื่อหรือสุ่มเรียก remote

Auto Heal ตรวจเลือดเป็นเปอร์เซ็นต์ เว้นคำขออย่างน้อย 2 วินาที ไม่ซ้อน callback และหยุดเมื่อเกิด error การปิด UI หยุดคำขอใหม่ แต่ยกเลิกคำขอที่ส่งไปแล้วไม่ได้

## ตรวจสอบในเกม

1. โหลดซ้ำแล้วเหลือ UI ชุดเดียว ทดสอบย่อ/เปิดและหมุนจอ
2. ทดสอบทีมเดียวกัน ศัตรูหลังกำแพง ตาย/เกิดใหม่
3. ปิด Aim Assist แล้วกล้องหยุดช่วยหมุน ปิด ESP แล้ว marker หาย
4. หลังเชื่อม adapter ตรวจการคืนค่าแรงถีบและการใช้ยาตาม inventory/cooldown
