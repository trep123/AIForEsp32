/**
 * @file        clock_display.cpp
 * @author      唐炳林-20260205028
 * @date        2026-12-17 00:01
 * @brief       通过低速开漏总线向 TM1638 写入段码。
 * @copyright   Copyright (c) 2026 唐炳林-20260205028. All rights reserved.
 */

#include "clock_display.h"

#include <Arduino.h>

#include <array>
#include <cstdint>

namespace clock_display {
namespace {
constexpr uint8_t kStrobe = 4;
constexpr uint8_t kClock = 5;
constexpr uint8_t kData = 6;
constexpr unsigned kDelayUs = 20;
constexpr uint8_t kAutoIncrement = 0x40;
constexpr uint8_t kFirstAddress = 0xc0;
constexpr uint8_t kEnableLowBrightness = 0x89;
constexpr uint8_t kDash = 0x40;
constexpr std::array<uint8_t, 10> kDigits{0x3f, 0x06, 0x5b, 0x4f, 0x66,
                                          0x6d, 0x7d, 0x07, 0x7f, 0x6f};
using Segments = std::array<uint8_t, 8>;

void write_byte(uint8_t value) noexcept {
    // 从最低位开始，先稳定数据，再释放时钟产生上升沿。
    for (int bit = 0; bit < 8; ++bit) {
        digitalWrite(kClock, LOW);
        digitalWrite(kData, value & 1U);
        delayMicroseconds(kDelayUs);
        digitalWrite(kClock, HIGH);
        delayMicroseconds(kDelayUs);
        value >>= 1;
    }
}

void select_chip(bool selected) noexcept {
    digitalWrite(kStrobe, selected ? LOW : HIGH);
    delayMicroseconds(kDelayUs);
    if (!selected) {
        digitalWrite(kData, HIGH);
    }
}

void send_command(uint8_t command) noexcept {
    select_chip(true);
    write_byte(command);
    select_chip(false);
}

void write_frame(const Segments& segments) noexcept {
    send_command(kAutoIncrement);
    select_chip(true);
    write_byte(kFirstAddress);
    for (const auto pattern : segments) {
        write_byte(pattern);
        write_byte(0);  // 奇数地址对应独立指示灯，全部关闭。
    }
    select_chip(false);
}
}  // namespace

void begin() noexcept {
    for (const auto pin : {kStrobe, kClock, kData}) {
        pinMode(pin, OUTPUT_OPEN_DRAIN);
        digitalWrite(pin, HIGH);
    }
    delayMicroseconds(kDelayUs);
    write_frame({});
    send_command(kEnableLowBrightness);
}

void show(int seconds) noexcept {
    Segments segments{};
    segments.fill(kDash);
    if (seconds >= 0 && seconds < 86400) {
        const std::array<int, 3> fields{seconds / 3600, seconds / 60 % 60, seconds % 60};
        for (std::size_t i = 0; i < fields.size(); ++i) {
            segments[3 * i] = kDigits[fields[i] / 10];
            segments[3 * i + 1] = kDigits[fields[i] % 10];
        }
    }
    write_frame(segments);
}
}  // namespace clock_display
