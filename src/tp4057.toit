
// Copyright (C) 2025 Toit Contributors
// Use of this source code is governed by an MIT-style license that can be
// found in the package's LICENSE file.   This also file includes derivative
// work from other authors and sources.  See accompanying documentation.

import gpio
import gpio.adc
import math
import log

/**
Toit Driver for the TP4057 Battery Charging IC.  See README.md.
*/

class Tp4057:
  /** DFRobot Beetle GPIO Pin connecting it to the ADC */
  static BEETLE-BATTERY-ADC-PIN   ::= 0
  /** Default curve for the SOC Estimator */
  static DEFAULT-SLOPE-K          ::= 10.0
  /** Default Battery full value */
  static DEFAULT-VOLTAGE_FULL     ::= 4.200
  /**
  Default Battery empty value.

  Choose a value above the hard cutoff of 2.75 V, to be gentle
  */
  static DEFAULT-VOLTAGE_EMPTY    ::= 3.300

  /* Default battery present voltage

  Useful in case of the use of a I2C battery guage like a MAX17048, which has a
  capacitor that throws off the TP4057
  */
  static BATTERY-PRESENT-VOLTAGE  ::= 0.050

  // Public Variables
  samples_/Deque          := Deque
  sample-size_/int        := 0
  sampling-tasks_/Map     := {:}
  sampling-wait/Duration  := Duration --ms=250
  logger_/log.Logger      := ?
  voltage-empty/float     := 0.0
  voltage-full/float      := 0.0
  midpoint-voltage/float  := 0.55  // fraction of the useful voltage range
  slope-k_/float           := 0.0

  // Private Variables
  pin_/gpio.Pin         :=?
  adc_/adc.Adc          :=?

  constructor
      --.voltage-empty/float=DEFAULT-VOLTAGE_EMPTY
      --.voltage-full/float=DEFAULT-VOLTAGE_FULL
      --adc-pin/gpio.Pin=(gpio.Pin BEETLE-BATTERY-ADC-PIN --pull-up)
      --logger/log.Logger=(log.default.with-name "tp4057"):
    logger_ = logger
    pin_ = adc-pin
    adc_ = adc.Adc pin_
    slope-k_ = DEFAULT-SLOPE-K

  /*
  $is-charging: determine if the cell is being charged

  NOT IMPLEMENTED (yet): not possible to determine without hardware mod on DFRobot
  Beetle ESP32-C6.  May be possible for separate modules.
  */
  //is-charging -> bool:
  //  return false

  /**
  $is-battery-present: Determine if battery is present.

  Fallible.  This is adjusted to account for MAX17048 type fuel gauge.  May
  be tied to USB voltage and therefore battery present may falesly indicate true
  when plugged into a power source.
  */
  is-battery-present -> bool:
    return (read-voltage > BATTERY-PRESENT-VOLTAGE)

  /**
  Sets a queue size for sampling.

  If sample-size is 0, flags read function to read directly.
  */
  set-sampling-size sample-size/int -> none:
    sample-size_ = sample-size
    stop-all-tasks_
    samples_.clear
    if sample-size_ > 0:
      samples_.reserve sample-size_
      samples_.fill --from=0 --to=sample-size_ (read-voltage --immediate)
      sampling-tasks_[sample-size] = task:: sampling-task_

  set-sampling-rate persec/int -> none:
    sampling-wait = Duration --ms=(1.0 / persec * 1000).round

  /**
  Returns voltage, selecting averaging scheme.
  */
  read-voltage -> float:
    if sample-size_ == 0:
      return read-voltage --immediate
    else:
      return read-voltage --average

  /**
  Returns voltage values via collected values.
  */
  read-voltage --average -> float:
    if sample-size_ == 0: return 0.0
    samples-total/float := 0.0
    samples_.do:
      //logger_.debug "read-voltage-average: adding $(it)"
      samples-total += it
    return (samples-total / samples_.size)

  /**
  Returns immediate single voltage measurement from the ADC.
  */
  read-voltage --immediate -> float:
    return (2 * adc_.get)

  /**
  Rough SoC estimator for a rested 1S Li-ion cell, implemented in software.
  */
  estimate-state-of-charge -> float:
    voltage := 0.0
    voltage = read-voltage
    // Map voltage into 0..1 window first
    voltage-percent := (voltage - voltage-empty) / (voltage-full - voltage-empty)
    // Logistic shaping around the mid-plateau
    estimate := 1.0 / ( 1.0 + (math.exp (-(slope-k_ * (voltage-percent - midpoint-voltage))) ))
    if estimate < 0.0: estimate = 0.0
    if estimate > 1.0: estimate = 1.0
    return (estimate * 100)

  /**
  Get Slope K for SOC estimator.
  */
  get-slope-k -> float:
    return slope-k_

  /**
  Set Slope K for SOC estimator.
  */
  set-slope-k value/float -> none:
    slope-k_ = value

  /**
  Background task collecting samples for averaging.
  */
  sampling-task_ --sleep-duration/Duration=(Duration --ms=250) -> none:
    voltage/float := 0.0
    while true:
      voltage = read-voltage --immediate
      samples_.remove-last
      samples_.add-first voltage
      // logger_.debug "sampling-task_: added $(%0.3f voltage) [Deque size:$(samples_.size)] - sleeping $(sleep-duration.in-ms)"
      sleep sleep-duration

  /**
  Clears out any tasks related to averaging, before adding more.
  */
  stop-all-tasks_ -> none:
    sampling-tasks_.keys.do:
      sampling-tasks_[it].cancel
      logger_.info "stop-all: stopped task '$(it)'"
    sampling-tasks_.clear
