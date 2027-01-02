# ESP32-C3 红外收发实验硬件说明

## 1. 接线依据

以 [REV 3.3 接线图](ESP32C3_integrated_V3.svg) 和 [当前固件](ir_replay/ir_replay.ino) 为准。断电接线，核对模块丝印和排针方向，再通过 U1 的 Type-C 口供电。各模块共地。

| 位号 | 硬件 | 电源与信号 |
|---|---|---|
| U1 | 合宙 CORE ESP32-C3 | 4 MB 外置 Flash，DIO 模式，USB 转串口 |
| U2 | 四路双向电平转换板 | LV 接 3.3 V，HV 接 5 V，前三路用于 U3，第四路用于 U5 |
| U3 | TM1638 LED&KEY | 5 V，STB、CLK、DIO 分别经 U2 接 GPIO4、5、6 |
| U4 | I²C 温湿度气压模块 | 3.3 V，GPIO0 为 SDA，GPIO1 为 SCL，本次固件不访问 |
| U5 | V1222 红外接收板 | 5 V，OUT → HV4 → LV4 → GPIO3 |
| U6 | V1221 红外发射板 | 5 V，GPIO10 → DAT，须先确认下述电平条件 |

**供电与信号电平要分别核对。** U6 的 DAT 必须支持 3.3 V 驱动且不会回送 5 V，才可直接连接 GPIO10。U5 的 OUT 必须经过 U2。禁止将 5 V 信号直接接到 ESP32-C3 GPIO。

正对红外模块元件面、排针向下，U5 从左到右为 GND、VCC、OUT，U6 为 GND、VCC、DAT。图中 U3 的排针顺序为 DIO、CLK、STB、GND、VCC，U4 为 VDD、SDA、GND、SCL。

## 2. 固件行为与排查

- 当前合宙板在 setup 开始时将 GPIO12、GPIO13 输出低电平，保持 D4、D5 熄灭。换板后先核对 Flash 占用和 LED 接法。
- [面板驱动](ir_replay/panel.cpp) 使用开漏方式操作 GPIO4–6，发送 0x42 后读取四字节键值。S1 对应首字节最低位，稳定 30 ms 后按下触发一次，松开后才能再次触发。
- GPIO3 采集接收头解调后的信号。程序跳过重复帧、自动重复帧、校验失败及溢出帧。显示值不足八位左补零，超过八位取左侧八位。未知协议显示库生成的哈希值。
- PulseDistance、PulseWidth 和未知协议的相邻段间隔小于 55 ms 时合并。每段接收缓冲区长度为 400，整组最多保存 1600 个时序值。出现 `RX overflow` 时该组失效，需重新学习。
- 有记录时按 S1，程序停止软件接收并初始化 GPIO10。支持编码发送的协议优先使用库发送，通用脉冲、未知或不支持编码发送的协议按 38 kHz 回放时序。发完等待 25 ms 再恢复接收。
- 接收板空闲微亮的原因未确定。软件暂停解码期间接收板仍有电，可能收到本机发出的红外光。可遮挡接收头对比指示灯变化，同时检查串口有无意外 RX 记录。TX 日志仅说明发送流程已执行。

## 3. 接线清单和引脚索引

### 3.1 模块连接

| 编号 | 端点 A | 端点 B | 网络 | 方向或线色 |
|---|---|---|---|---|
| W01 | U1.02 IO00 | U4.SDA | I2C_SDA | 双向/绿 |
| W02 | U1.03 IO01 | U4.SCL | I2C_SCL | 主控时钟，允许从机拉低/黄 |
| W03 | U1.07 GND | U4.GND | GND | 黑 |
| W04 | U1.13 3.3V | U4.VDD | 3V3 | 橙 |
| W05 | U1.17 GND | U5.GND | GND | 黑 |
| W06 | U1.16 5V | U5.VCC | 5V | 红 |
| W07 | U5.OUT | U2.HV4 | IR_OUT_H | U5→U2 |
| W08 | U1.22 IO06 | U2.LV3 | DIO_L | 双向/绿 |
| W09 | U1.25 GND | U2.GND(L) | GND | 黑 |
| W10 | U1.26 3.3V | U2.LV | 3V3 | 橙 |
| W11 | U1.27 IO05 | U2.LV2 | CLK_L | U1→U2/黄 |
| W12 | U1.28 IO04 | U2.LV1 | STB_L | U1→U2/紫 |
| W13 | U1.31 5V | U2.HV | 5V | 红 |
| W14 | U1.32 GND | U2.GND(H) | GND | 黑 |
| W15 | U2.HV3 | U3.DIO | DIO_H | 双向/绿 |
| W16 | U2.HV2 | U3.CLK | CLK_H | U2→U3/黄 |
| W17 | U2.HV1 | U3.STB | STB_H | U2→U3/紫 |
| W18 | U1.16 5V | U3.VCC | 5V | 红 |
| W19 | U1.14 GND | U3.GND | GND | 黑 |
| W20 | U2.LV4 | U1.20 IO03 | IR_OUT_L | U2→U1 |
| W21 | U1.17 GND | U6.GND | GND | 黑 |
| W22 | U1.16 5V | U6.VCC | 5V | 红 |
| W23 | U1.21 IO10 | U6.DAT | IR_TX | U1→U6 |

### 3.2 U1 全部32个物理端子（逐脚硬件定义）

本表的 P01–P32 是合宙核心板的端子位置编号，不是 ESP32-C3 芯片封装引脚号，也不是 Arduino GPIO 参数。采用本项目二维符号的编号方式：左列 P01–P16，右列 P17–P32，均自上向下。实际背面观看时左右会互换；先以 USB 接口所在端和实物丝印确定方向。

状态解释：`USED` 为当前必需连接；`POWER_UNUSED` 为同名电源空置端；`RESERVED` 为保留不使用；`RESTRICTED` 为受启动、Flash、USB 或板型限制；`NC` 为不得连接。未使用的端子不代表可以由 Agent 自行接线。

| 物理号 | 实物/官方名称（含符号别名） | 芯片 GPIO | 电气属性与功能 | 当前连接/状态 | 使用限制及判定 |
|---:|---|---:|---|---|---|---|
| P01 | GND | — | 公共地，0V | POWER_UNUSED | 可用于断电测地线导通；不是 GPIO0 |
| P02 | IO00 / TX1 / A0 | 0 | 数字双向、ADC1_CH0；可复用 UART1 TX | USED：W01，U4 SDA | 开漏，空闲高；不得同时做串口、ADC、PWM |
| P03 | IO01 / RX1 / A1 | 1 | 数字双向、ADC1_CH1；可复用 UART1 RX | USED：W02，U4 SCL | 开漏时钟，空闲高；不允许强推高或同时开 Serial1 |
| P04 | IO12 / LED | 12 | 板载 LED D4（适用板型）；也属 Flash 信号脚 | RESTRICTED | 当前板默认输出低电平，仅用户指定该灯做 LED 实验时例外（见第 2 节） |
| P05 | IO18 | 18 | USB D−，可复用数字 IO | RESTRICTED：USB 保留 | 原生 USB 连接时禁止改模式、拉电平或外接模块 |
| P06 | IO19 | 19 | USB D+，可复用数字 IO | RESTRICTED：USB 保留 | 与 P05 一起保留，防止下载/日志/JTAG 中断 |
| P07 | GND | — | 公共地 | USED：W03，U4 GND | 与 P01 等 GND 同网 |
| P08 | RX0 / U0_RX（二维符号误标 TX0） | 20 | UART0 默认接收；数字双向能力 | RESERVED：下载/调试 | 输入数据来自串口 TX；经典款可能接板载 USB 转串口，禁止另一个输出争用 |
| P09 | TX0 / U0_TX（二维符号误标 RX0） | 21 | UART0 默认发送；数字双向能力 | RESERVED：下载/调试 | 可能输出 ROM 启动日志；不能当恒定电平输出 |
| P10 | IO13 / LED | 13 | 板载 LED D5（适用板型）；也属 Flash 信号脚 | RESTRICTED | 当前板默认输出低电平，仅用户指定该灯做 LED 实验时例外（见第 2 节） |
| P11 | NC | — | 无定义连接 | NC | 不接电源、地或信号，不当作接线中转 |
| P12 | EN / RESET / REST | — | 芯片使能/硬件复位控制 | RESERVED | 低电平复位、高电平释放；不得用作普通 IO，不得接 5V |
| P13 | 3.3V | — | 板上 3V3 电源网络 | USED：W04，U4 VDD | USB 供电时作为受限电源输出，不外加独立电源 |
| P14 | GND | — | 公共地 | USED：W19，U3 GND | TM1638 回流地，与其他模块共地 |
| P15 | PWR / PWB | — | 板级 3.3V 供电控制 | RESERVED | 官方描述高电平有效；本项目悬空，不试验其开关动作，不当 GPIO/电源输出 |
| P16 | +5V / 5V | — | USB VBUS 5V 网络 | USED：W18、W06、W22，U3/U5/U6 VCC | 不与3.3V短接，不用 GPIO 供电替代 |
| P17 | GND | — | 公共地 | USED：W05、W21 | U5、U6 共地 |
| P18 | 3.3V | — | 板上 3V3 电源 | POWER_UNUSED | 留空 |
| P19 | IO02 / SPICK | 2 | ADC1_CH2、SPI2 SCK 复用；启动采样脚 | RESTRICTED | 保持空置；上电/复位不要外部强拉低 |
| P20 | IO03 / SPIMOSI | 3 | ADC1_CH3、SPI2 MOSI 复用、数字双向 | USED：W20，经 U2 LV4 接 U5 OUT | 仅输入；低有效为预期，禁止输出、ADC/PWM、SPI 占用 |
| P21 | IO10 / SPIMISO | 10 | 数字输出 | USED：W23，U6 DAT | 3.3 V 发射信号 |
| P22 | IO06 | 6 | 数字双向，可路由外设信号 | USED：W08，U2 LV3 → U3 DIO | 写阶段拉低/释放，读阶段高阻或开漏释放；禁止推挽高与从机争用 |
| P23 | IO07 / SPICS | 7 | 数字双向、SPI2 CS 复用 | RESERVED | 通用候选 IO，但本项目未连接、不主动翻转 |
| P24 | IO11 / PB_11 | 11 | VDD_SPI，特定条件可作为数字 IO | RESTRICTED | 不设置模式，不烧写 eFuse；默认不是可用扩展 GPIO |
| P25 | GND | — | 公共地 | USED：W09，U2 GND(L) | U2 非隔离型，两侧 GND 同网 |
| P26 | 3.3V | — | 板上 3V3 电源网络 | USED：W10，U2 LV | 低压侧上拉参考，不得接 HV |
| P27 | IO05 / SCL | 5 | 数字双向；ADC2_CH0（受芯片限制） | USED：W11，U2 LV2 → U3 CLK | TM时钟，建议开漏低速；不是当前 I²C SCL；不调用 ADC2 |
| P28 | IO04 / SDA / A4 | 4 | 数字双向、ADC1_CH4 | USED：W12，U2 LV1 → U3 STB | 低电平选通，空闲释放为高；不是当前 I²C SDA |
| P29 | IO08 | 8 | 数字双向，启动采样脚 | RESTRICTED | 保持空置；避免上电下拉，尤其不能与 GPIO9 同时为低 |
| P30 | IO09 / BOOT | 9 | 启动采样脚、板载 BOOT 键 | RESTRICTED | 按键低有效；正常启动保持高；只按烧录流程操作 |
| P31 | +5V / 5V | — | USB VBUS 5V 网络 | USED：W13，U2 HV | 高压侧上拉参考，不能进入 LV/GPIO |
| P32 | GND | — | 公共地 | USED：W14，U2 GND(H) | 与 P25 同地，非隔离电源地 |

**端子名称冲突的处理：** 用户背面照片中 UART 两脚按本编号为 P08=RX0、P09=TX0；合宙官方端子表也为 P08=U0_RX(GPIO20)、P09=U0_TX(GPIO21)。项目二维符号的 TX0/RX0 次序与两者不同。当前两脚未接线，因此无需改变本实验接线；若后续维护EDA符号，应纠正这两个未使用脚的文字。P12 的 EN/REST 与官方 RESET 均指复位控制；P15 的 PWR/PWB 名称按实物与官方资料对照，当前不连接。

### 3.3 芯片 GPIO0–GPIO21 按编号查询（含未引出的 GPIO）

以下为芯片能力与本板实际资源的交叉索引。数字 GPIO 不自带统一的高/低有效含义，具体由外设或应用决定。ADC、UART、SPI、USB 是复用能力，不代表可以同时在一个端子上使用。

| 芯片编号 | U1 端子 | 芯片/板级主要能力 | 当前资源分级 | 本项目初始化及禁止项 |
|---:|---|---|---|---|
| GPIO0 | P02 | ADC1_CH0、RTC IO、UART1 TX（板级推荐复用） | ACTIVE | Wire SDA；禁止 Serial1 TX、ADC 或其它 GPIO 驱动 |
| GPIO1 | P03 | ADC1_CH1、RTC IO、UART1 RX（板级推荐复用） | ACTIVE | Wire SCL；禁止 Serial1 RX、ADC 或其它 GPIO 驱动 |
| GPIO2 | P19 | ADC1_CH2、RTC IO、SPI2 SCK、strapping | BOOT_RESERVED | 不配置；不要影响复位采样 |
| GPIO3 | P20 | ADC1_CH3、RTC IO、SPI2 MOSI | ACTIVE | IR 接收 INPUT；禁止输出 |
| GPIO4 | P28 | ADC1_CH4、RTC IO、板级 SDA 复用 | ACTIVE | TM STB，开漏释放高；禁止默认 I²C、ADC、外部 JTAG |
| GPIO5 | P27 | ADC2_CH0、RTC IO、板级 SCL 复用 | ACTIVE | TM CLK，开漏释放高；禁止默认 I²C、ADC2、外部 JTAG |
| GPIO6 | P22 | 数字 IO、外设矩阵、外部 JTAG 复用 | ACTIVE | TM DIO，开漏/输入；禁止 SPI 或调试复用抢占 |
| GPIO7 | P23 | 数字 IO、SPI2 CS 复用、外部 JTAG 复用 | SPARE_UNASSIGNED | 空置；候选能力不代表许可使用 |
| GPIO8 | P29 | 数字 IO、strapping、启动日志相关 | BOOT_RESERVED | 不配置，尤其不下拉 |
| GPIO9 | P30 | 数字 IO、strapping、BOOT 按键 | BOOT_RESERVED | 不配置；不将 BOOT 作为应用按键 |
| GPIO10 | P21 | 数字输出 | ACTIVE | U6 DAT，首次有效回发时初始化 |
| GPIO11 | P24 | VDD_SPI/条件式 GPIO | FLASH_RESERVED | 不访问，不更改 eFuse |
| GPIO12 | P04 | SPIHD、特定外置 DIO Flash 板的板载 LED D4 | FLASH_CONDITIONAL | 当前板默认输出低电平，仅用户指定该灯做 LED 实验时例外（见第 2 节） |
| GPIO13 | P10 | SPIWP、特定外置 DIO Flash 板的板载 LED D5 | FLASH_CONDITIONAL | 当前板默认输出低电平，仅用户指定该灯做 LED 实验时例外（见第 2 节） |
| GPIO14 | 未引出 | Flash CS0（片选） | FLASH_RESERVED | 禁止应用层访问 |
| GPIO15 | 未引出 | Flash CLK（时钟） | FLASH_RESERVED | 禁止应用层访问 |
| GPIO16 | 未引出 | Flash D0（SPID） | FLASH_RESERVED | 禁止应用层访问 |
| GPIO17 | 未引出 | Flash D1（SPIQ） | FLASH_RESERVED | 禁止应用层访问 |
| GPIO18 | P05 | 原生 USB D− | USB_RESERVED | 不改变模式、电平或复用 |
| GPIO19 | P06 | 原生 USB D+ | USB_RESERVED | 同上 |
| GPIO20 | P08 | UART0 RX | DEBUG_RESERVED | 保留 UART0，经典款连接板载串口桥 |
| GPIO21 | P09 | UART0 TX | DEBUG_RESERVED | 保留 UART0，可能发送启动信息 |
