# 第一次作业 · ESP32-C3 数字时钟设计

**[阅读作业 PDF（7 页）](report/唐炳林-第一次作业.pdf)**　|　[Arduino 源码](tm1638_clock/)　|　[测试记录](report/data/)

课程为 AI驱动单片机及接口技术，指导教师罗开武。正文见第 1–3 页，完整程序见第 4–7 页。

本项目使用 Arduino IDE 或 Arduino CLI 编译和烧录 ESP32-C3。开发板选择 ESP32C3 Dev Module，当前实板使用 4 MB 外置 Flash、DIO 模式及 USB 转串口。

实验前请阅读 [硬件与实验规范](ESP32C3_Integrated_Info.md)。当前板在 setup() 开头将 GPIO12、GPIO13 设为低电平输出，只有明确指定的 D4/D5 实验可以点亮对应灯。

## TM1638 北京时间时钟

作者为唐炳林-20260205028。用 Arduino IDE 打开 `tm1638_clock/tm1638_clock.ino`。
使用 Arduino-ESP32 4.0.0，选择 DIO、4 MB、USB CDC On Boot Disabled。
GPIO4、5、6 通过电平转换模块分别连接 STB、CLK、DIO。无需外部显示库。

在项目根目录用 Arduino CLI 1.6.0 编译和上传时，按实际设备替换端口。

```sh
board=esp32:esp32:esp32c3:FlashMode=dio,FlashSize=4M,CDCOnBoot=default
arduino-cli compile -b "$board" tm1638_clock
arduino-cli upload -b "$board" -p /dev/ttyACM0 tm1638_clock
```

时钟离线运行，复位或断电重启后显示八条横线。打开 115200 波特率串口监视器，选择换行，
输入六位北京时间，例如 `083005`，数码管应显示 `08-30-05`。非法输入返回 `ERR HHMMSS`，
不改变当前时间。发送 `235959` 后下一秒应显示 `00-00-00`。测试后重新校时。

在 Linux 上关闭串口监视器后，也可以用以下命令同步电脑时间。

```sh
(
    exec 3<>/dev/ttyACM0
    stty -F /dev/ttyACM0 115200 raw -echo -hupcl
    sleep 2
    TZ=Asia/Shanghai date +%H%M%S >&3
)
```

## 课程作业与测试

作业首页四行居中。顶行为“AI驱动单片机及接口技术 · 第一次作业”，依次往下为实验题目、实验要点、姓名 · 班级 · 学号 · 日期。首页页脚列指导教师罗开武。序号由 `task-title("一")` 生成，实验题目用 `topic`，实验要点用 `subtitle`。日期按实际实验记录填写。

作业固定六个一级标题，依次为“目的”“原理”“实验器材”“实验内容与操作步骤”“实验收获”“附录”。调试过程和测试结果写在操作步骤中，附录按源文件行号收录完整程序，包括主程序、头文件和驱动实现。修改已有作业时页数可增加，不少于原稿。测试卷继续采用原有题型和计分版式。

表格统一用三线表，题注在上。各页正文尽量落在同一底线上，保留正常页边距和页脚。先安排内容，再用 `#balance()` 平分相邻小节间的少量余量。用 `program-pages` 按页列出源文件。跨页时仅指定前一段的末行 `stop`，下一段自动续排。每个文件最后一段省略 `stop`，读取到文件末尾。

[第一次作业](report/唐炳林-第一次作业.pdf) 的入口为 `report/assignment.typ`。本地模板用 `task-title("一")` 生成作业标题，用 `task-title("一", kind: "测试")` 生成测试标题。PDF 文件名为“唐炳林-主标题.pdf”。从仓库根目录编译，以便直接读取 Arduino 源文件。使用 Typst 0.15.1，字体为 Noto Serif CJK SC、Noto Sans CJK SC 和 Ubuntu Mono。

使用 Typst CLI 可直接生成报告。

```sh
typst compile --root . report/assignment.typ report/唐炳林-第一次作业.pdf
```

本机已配置作业模板，可改用以下命令编译并检查每页底部留白。

```sh
python3 ~/.codebuddy/skills/esp32作业模板/scripts/build.py report/assignment.typ --root . -o report/唐炳林-第一次作业.pdf --strict
```
