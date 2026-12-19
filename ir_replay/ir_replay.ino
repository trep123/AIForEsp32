#include <Arduino.h>
#define RAW_BUFFER_LENGTH 400
#define NO_LED_FEEDBACK_CODE
#include <IRremote.hpp>
#include "panel.h"

namespace {
constexpr uint8_t kReceive = 3;
constexpr uint8_t kTransmit = 10;
IRData saved{};
constexpr uint32_t kGroupGapUs = 55000;
uint16_t timings[1600]{};
unsigned parts = 0;
uint16_t count = 0;
char digits[17]{};

void learn() {
    const auto& frame = IrReceiver.decodedIRData;
    constexpr auto invalid = IRDATA_FLAGS_IS_REPEAT | IRDATA_FLAGS_IS_AUTO_REPEAT |
                             IRDATA_FLAGS_PARITY_FAILED | IRDATA_FLAGS_WAS_OVERFLOW;
    if ((frame.flags & invalid) || IrReceiver.irparams.rawlen < 6) {
        return;
    }
    const uint32_t gap = uint32_t(frame.initialGapTicks) * MICROS_PER_TICK;
    const bool generic = frame.protocol == PULSE_DISTANCE || frame.protocol == PULSE_WIDTH ||
                         frame.protocol == UNKNOWN;
    // 20/40 ms 的段间空白超过 8 位 tick 的范围，统一保存微秒数。
    const bool append = generic && count && gap < kGroupGapUs &&
                        (saved.protocol == PULSE_DISTANCE || saved.protocol == PULSE_WIDTH ||
                         saved.protocol == UNKNOWN);
    if (!append) {
        saved = frame;
        parts = count = 0;
        const int width = constrain((frame.numberOfBits + 3) / 4, 8, 16);
        snprintf(digits, sizeof digits, "%0*llX", width,
                 static_cast<unsigned long long>(frame.decodedRawData));
    } else if (count + frame.rawlen > 1600) {
        count = 0;
        Serial.println("RX overflow");
        return;
    } else {
        timings[count++] = gap;
    }
    for (unsigned i = 1; i < frame.rawlen; ++i) {
        const int duration = IrReceiver.irparams.rawbuf[i] * MICROS_PER_TICK;
        timings[count++] = duration + ((i & 1) ? -MARK_EXCESS_MICROS : MARK_EXCESS_MICROS);
    }
    ++parts;
    if (!append) {
        panel::show(digits);
    }
    IrReceiver.printIRResultShort(&Serial);
    Serial.printf("RX %.8s parts=%u timings=%u\n", digits, parts, count);
}

void replay() {
    if (!count) {
        Serial.println("S1 EMPTY");
        return;
    }
    IrReceiver.stop();
    IrSender.begin(kTransmit);
    if (saved.protocol == UNKNOWN || saved.protocol == PULSE_WIDTH ||
        saved.protocol == PULSE_DISTANCE || !IrSender.write(&saved, 0)) {
        IrSender.sendRaw(timings, count, 38);
    }
    delay(25);
    IrReceiver.start();
    Serial.printf("TX %.8s parts=%u\n", digits, parts);
}
}  // namespace

void setup() {
    for (const auto pin : {12, 13}) {
        pinMode(pin, OUTPUT);
        digitalWrite(pin, LOW);
    }
    Serial.begin(115200);
    panel::begin();
    panel::show("--------");
    IrReceiver.begin(kReceive, false);
    Serial.println("READY GROUP RX=3 TX=10 S1=replay");
}

void loop() {
    if (IrReceiver.decode()) {
        learn();
        IrReceiver.resume();
    }
    static bool candidate = false;
    static bool stable = false;
    static uint32_t changed = 0;
    const bool down = panel::pressed();
    if (down != candidate) {
        candidate = down;
        changed = millis();
    } else if (down != stable && millis() - changed >= 30) {
        stable = down;
        if (stable) {
            replay();
        }
    }
    delay(4);
}
