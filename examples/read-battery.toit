// Copyright (C) 2025 Toit Contributors
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the EXAMPLES_LICENSE file.

import tp4057 show *

main:
  tp4057-driver := Tp4057
  instant  := 0.0
  averaged := 0.0
  soc := 0.0

  // Note that with these settings it can take up to 25 seconds or so for the
  // average values to smooth out.
  tp4057-driver.set-sampling-size 256
  tp4057-driver.set-sampling-rate 10

  while true:
    instant = tp4057-driver.read-voltage --immediate
    averaged = tp4057-driver.read-voltage
    soc = tp4057-driver.estimate-state-of-charge
    print "TP4057 Example \tNow: $(%0.3f instant)v \tAverage: $(%0.3f averaged)v \tSOC: $(%0.1f soc)%"
    sleep --ms=500
