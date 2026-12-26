# FPGA DDS Function Generator (Arty A7-35T + MCP4725 DAC)

Đồ án **Thực tập cơ sở 2** — Học viện Kỹ thuật Mật mã (Khoa Điện tử - Vi mạch).

- **Đề tài:** Thiết kế bộ phát sóng hàm (Function Generator) tạo 4 dạng sóng **Sin / Vuông / Tam giác / Răng cưa** 12-bit xuất ra DAC I2C MCP4725 trên FPGA.
- **Kit phát triển:** Digilent Arty A7-35T (`xc7a35ticsg324-1L`, clock hệ thống `100 MHz`)
- **Module DAC:** CJMCU-MCP4725 (12-bit I2C DAC, chế độ High-Speed Continuous Fast-Mode `1.5625 MHz` → **`86.8 kSPS`**)
- **Công cụ:** Xilinx Vivado 2022.2 (Pure RTL Verilog + VIO/ILA)
- **Sinh viên thực hiện:** Nguyễn Đức Bình — MSSV: `DT070204` — Lớp: `L02`

---

## 1. Kết nối phần cứng

Kết nối module **CJMCU-MCP4725** vào cổng **Pmod JA** trên Kit **Arty A7-35T** và đưa ngõ ra `OUT` lên máy hiện sóng:

| Chân CJMCU-MCP4725 | Chân Pmod JA (Arty A7-35T) | Chân FPGA | Ghi chú |
| :--- | :--- | :--- | :--- |
| `VCC` | Pin 6 (`3V3`) | — | **Bắt buộc dùng nguồn 3.3V** (không cấp 5V vào Bank 15 `LVCMOS33`) |
| `GND` | Pin 5 (`GND`) | — | Nối chung mass với que đen máy hiện sóng |
| `SCL` | Pin 1 (`JA1`) | `G13` | Xung nhịp I2C (`1.5625 MHz` HS-Mode) |
| `SDA` | Pin 2 (`JA2`) | `B11` | Dữ liệu I2C hai chiều (`IOBUF` + `PULLUP true`) |
| `A0` | `GND` | — | Cố định địa chỉ I2C 7-bit là `0x60` (byte ghi `0xC0`) |
| `OUT` | — | — | Ngõ ra tương tự `0 V – 3.3 V` nối vào que đo máy hiện sóng |

---

## 2. Điều khiển

Hệ thống hỗ trợ **2 chế độ điều khiển** chuyển đổi trực tiếp bằng công tắc **`SW0`** (chân `A8`):

- `SW0 = 0` *(mặc định)*: Điều khiển độc lập bằng **nút nhấn cứng** trên board Arty A7-35T.
- `SW0 = 1`: Điều khiển từ máy tính qua **Vivado Hardware Manager (VIO)**.

### Trên Kit Arty A7-35T (`SW0 = 0`)

- **4 nút nhấn điều khiển** (`BTN0..BTN3`, đã qua bộ đồng bộ 2 tầng Flip-Flop và chống dội `20 ms`):
  - `BTN0` (chân `D9`): Chuyển vòng 4 dạng sóng theo thứ tự **Sin → Vuông → Tam giác → Răng cưa**.
  - `BTN1` (chân `C9`): Tăng nấc tần số (từ mức `0` lên tối đa mức `7`).
  - `BTN2` (chân `B9`): Giảm nấc tần số (từ mức `7` xuống tối thiểu mức `0`).
  - `BTN3` (chân `B8`): **Reset** đồng bộ (giữ pha về `0` khi đang nhấn giữ).
- **4 LED đơn (`LD4..LD7`)** hiển thị dạng sóng đang phát theo mã One-Hot (hoạt động ở cả chế độ Nút cứng và VIO):
  - `LD4` (chân `H5`): Sóng **Sin** (`sel = 00`) — *mặc định khi cấp nguồn*.
  - `LD5` (chân `J5`): Sóng **Vuông** (`sel = 01`).
  - `LD6` (chân `T9`): Sóng **Tam giác** (`sel = 10`).
  - `LD7` (chân `T10`): Sóng **Răng cưa** (`sel = 11`).
- **8 nấc tần số cài sẵn** khi điều chỉnh bằng `BTN1` / `BTN2` (mặc định khi cấp nguồn là **nấc 2 — `200 Hz`**):

| Nấc (`freq_idx`) | Tần số ngõ ra | Giá trị `FTW` (Hex) | Số mẫu DAC / chu kỳ (@ `86.8 kSPS`) |
| :---: | :---: | :---: | :---: |
| `0` | `50 Hz` | `0000_0863` | ~1736 mẫu |
| `1` | `100 Hz` | `0000_10C7` | ~868 mẫu |
| **`2` (Mặc định)** | **`200 Hz`** | **`0000_218E`** | **~434 mẫu** |
| `3` | `500 Hz` | `0000_53E3` | ~174 mẫu |
| `4` | `633 Hz` | `0000_6A33` | ~137 mẫu |
| `5` | `1000 Hz` | `0000_A7C6` | ~87 mẫu |
| `6` | `2000 Hz` | `0001_4F8B` | ~43 mẫu |
| `7` | `5000 Hz` | `0003_46DC` | ~17 mẫu |

### Qua Vivado Hardware Manager — VIO & ILA (`SW0 = 1`)

Khi gạt `SW0 = 1`, mở tab **`hw_vio_1`** trong Vivado Hardware Manager để điều khiển tùy ý:

- `vio_0_probe_out0` (`rst`, 1-bit): `0` = Chạy bình thường | `1` = Reset bộ tích lũy pha về `0`.
- `vio_0_probe_out1[1:0]` (`sel`, 2-bit):
  - `00` : Sóng **Sin**
  - `01` : Sóng **Vuông**
  - `10` : Sóng **Tam giác**
  - `11` : Sóng **Răng cưa**
- `vio_0_probe_out2[31:0]` (`ftw`, 32-bit Hex): Từ điều chỉnh tần số (Frequency Tuning Word), tính theo công thức:
  $$\text{FTW} = \text{round}\!\left(\frac{f_{\text{out}} \times 2^{32}}{100\,000\,000}\right)$$
  - Ví dụ: nhập `0000_218E` → `200 Hz`, `0000_6A33` → `633 Hz`, `0000_A7C6` → `1000 Hz`.
  - *(Lưu ý: giá trị khởi tạo mặc định của VIO là `0080_0000` tương ứng `195,3 kHz` vượt quá tốc độ lấy mẫu của DAC I2C; sau khi gạt `SW0 = 1`, hãy nhập lại giá trị FTW thấp như `0000_218E` và bấm Commit để quan sát sóng rõ nét trên máy hiện sóng).*
- Tab **`hw_ila_1`**: Thu bắt thời gian thực 1024 mẫu đồng thời cho cả 5 tín hiệu `sin[11:0]`, `sqr[11:0]`, `w_tri[11:0]`, `saw[11:0]`, `dac_data[11:0]`.

---

## 3. Cấu trúc thư mục

```text
function-generator/
├── function_generator.srcs/
│   ├── sources_1/
│   │   ├── new/
│   │   │   ├── dds_core.v          # Lõi DDS 32-bit, bảng tra 1/4 chu kỳ Sin (64x11-bit), 4 dạng sóng 12-bit
│   │   │   ├── i2c_mcp4725.v       # Bộ điều khiển I2C HS-Mode (1.5625 MHz, 86.8 kSPS) dùng Xilinx IOBUF
│   │   │   └── btn_wave_ctrl.v     # Chống dội 4 nút nhấn (20 ms), 8 nấc tần số, MUX SW0, giải mã LED
│   │   └── bd/design_1/            # Block Design tích hợp RTL + VIO + ILA
│   ├── constrs_1/new/a7_100t.xdc   # Gán chân vật lý & ràng buộc clock 100 MHz cho Arty A7-35T
│   └── sim_1/new/tb_top_func.v     # Testbench tự kiểm tra (4 bài test: dạng sóng, tần số, MUX, Reset)
├── function_generator.xpr          # Project Vivado 2022.2
├── add_btn_ctrl.tcl                # Script Tcl tự động nối khối btn_wave_ctrl vào Block Design
├── function_generator_ready_to_flash.bit  # Bitstream biên dịch sẵn, nạp trực tiếp vào Arty A7-35T
├── function_generator_ready_to_flash.ltx  # File probes cho VIO / ILA tương ứng với bitstream trên
├── .gitignore
└── README.md
```

---

## 4. Thông số kỹ thuật & Tài nguyên FPGA (Vivado 2022.2 — `impl_1`)

| Hạng mục | Pure RTL (`dds_core` + `i2c_mcp4725` + `btn_wave_ctrl`) | Toàn hệ thống (kèm VIO + ILA + Debug Hub) |
| :--- | :---: | :---: |
| **Slice LUTs** | `217` (`1.04%`) | `1,780 / 20,800` (`8.56%`) |
| **Flip-Flops (FF)** | `207` (`0.50%`) | `2,889 / 41,600` (`6.94%`) |
| **BRAM (36 Kb)** | `0` (`0%`) | `2 / 50` (`4.00%`, chỉ dùng cho ILA) |
| **DSP48E1** | `0` (`0%`) | `0 / 90` (`0%`) |
| **Timing (@ 100 MHz)** | — | `WNS = +2.851 ns`, `WHS = +0.054 ns` ($f_{\max} \approx 139.88\,\text{MHz}$) |

- **Độ phân giải tần số DDS:** $\Delta f = 100\,\text{MHz} / 2^{32} \approx 0.02328\,\text{Hz}$.
- **Sai số đo thực tế trên máy hiện sóng Rigol DS1102E:** Đặt `633 Hz` đo được `632.9 Hz` (`Prd = 1.580 ms`, sai số $\approx 0.016\%$), biên độ toàn thang `0 V – 3.3 V`.

---

## 5. Hướng dẫn nạp nhanh & Mô phỏng

### Nạp trực tiếp lên Arty A7-35T (không cần biên dịch lại)
1. Cắm cáp USB từ Arty A7-35T vào máy tính và kết nối module MCP4725 theo bảng ở **Mục 1**.
2. Mở **Vivado → Open Hardware Manager → Open Target → Auto Connect**.
3. Chọn **Program Device**:
   - **Bitstream file:** `function_generator_ready_to_flash.bit`
   - **Debug probes file:** `function_generator_ready_to_flash.ltx`
4. Bấm **Program** → đảm bảo `SW0 = 0` và nhấn `BTN0..BTN3` để kiểm tra ngay các dạng sóng trên máy hiện sóng.

### Chạy mô phỏng chức năng
1. Mở `function_generator.xpr` bằng Vivado 2022.2.
2. Chọn **Flow Navigator → Simulation → Run Simulation → Run Behavioral Simulation**.
3. Nhấn **Run All (`F3`)** và xem kết quả tại tab **Tcl Console** (`TAT CA TEST DAT`, `0` lỗi).

---

## 6. Video demo chạy sản phẩm

👉 [Xem video demo thực tế trên Google Drive](https://drive.google.com/drive/folders/1Azjhdbdl_Cp3Y5QFaS5gW6Wd_Xp1uWsa?usp=sharing)
