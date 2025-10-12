# Toit Driver for the TP4057 Battery Charging IC

> [!WARNING]
> The TP4057 available to me is built into the [DFRobot ESP32c6
> Beetle](https://wiki.dfrobot.com/SKU_DFR1117_Beetle_ESP32_C6).  In this case
> it has been wired in way that certain capabilities are unavailable.  Operation
> with a dedicated/separate TP4057 IC has not been validated.


## Application
The TP4057 is a charging IC built into some modules with dedicated charging
capability, as well as incorporated into some products such as the DFRobot
Beetle [Wiring
Diagram](https://dfimg.dfrobot.com/5d57611a3416442fa39bffca/wiki/9d604fbb6adc34d2670e9d7c83158413.pdf).
The designers using this chip do various things:
- Put an LED on the CHG pin - without tying that to a MCU pin.  This may save a
  microcontroller pin on the board, but prevents it being informed of the CHG
  state.
- Tie the USB to the battery directly - meaning information about battery
  presence is also not able to be given to the microcontroller.
- Leave the STDBY pin disconnected - this pin informs the charge is complete -
  when disconnected, is also not able to be used by the microcontoller.

These choices may be for various good reasons (e.g., saving pins on the
microcontroller, however, at this end we have to design drivers to be able to
cope!

### DFRobot DFR1117 Beetle
In the case of this board, a the TP4037 is wired to the ESP32 GPIO0
(ADC1_CH0) via a resistor divider.  The ADC has a 12-bit resolution, meaning it
converts the input voltage into a value from 0 to 4095.  Given we know the
resistor divider values, we can work backwards to find the voltage on the pin.
In this case, because USB (power in) is tied directly to it, the ADC will see
the USB voltage (not the battery's voltage) when the device is plugged into USB.

Some modifications could be made and potentially a pin consumed in order to
adjust this, but that is beyond the scope of this work.All is not lost however.
When the device is powered by a battery, the ADC can still be used to determine
voltage.

### Other Modules using TP4057
If your module runs on a different pin, please adjust when establishing the
class.  Connecting an ADC pin from your ESP32 to any of the other mass produced
TP4057 module (or your own naked IC design) has not been tested.  However, this
code may function well for your own resistor divider and ADC pin combination.

## Usage
This driver simply does a reading calulation with the information about the
built-in resistor divider.  A driver may not really be necessary for such a
simple task, however this driver seeks to establish a State of Charge (SOC%)
suggesting how full the battery is.  There is extra maths around this, so a
driver was made to abstract this from the user.  Functions:
- `read-voltage` - reads voltage (in Volts)
- `set-sampling-size` - setting this > 0 enables (exponential moving) average across the samples.  **Be aware this uses ESP32 resources**: this function starts a task in the background which collects and averages the data in software using the ESP32, with the sampling size and rate specified.  Setting it to 0 again cancels the task.
- `set-sampling-rate` - how many samples per second
- `estimate-state-of-charge` - estimates state of charge of the cell, using slope K.
- `set-slope-k` and `get-slope-k` - Configuring this value sets the slope of the
  SOC model.  Its purpose is to ensure voltages below ~3.5 map close to empty
  and voltages above ~4.1 map close to full, while giving a flatter middle
  region.  Default value is 10.0.

## Not Implemented (Yet) in this version
Given that I don't have a separate TP4057 IC, I can't test or complete the
following functions/ideas:
- 'is-present' would indicate the presence of a battery
- 'is-battery-charging' would indicate that the cell is charging

## Examples
See Examples folder.

## Credits and Links:
- TP4057 [Datasheet](https://mm.digikey.com/Volume0/opasdata/d220001/medias/docus/5010/TP4057.pdf)
- More about this device from [DFRobot](https://wiki.dfrobot.com/SKU_DFR1117_Beetle_ESP32_C6), including a [basic tutorial](https://wiki.dfrobot.com/SKU_DFR1075_FireBeetle_2_Board_ESP32_C6_Basic_Tutorial) and [wiring diagrams](https://dfimg.dfrobot.com/5d57611a3416442fa39bffca/wiki/9d604fbb6adc34d2670e9d7c83158413.pdf)
- [Example Arduino code](  https://wiki.dfrobot.com/SKU_DFR1075_FireBeetle_2_Board_ESP32_C6_Basic_Tutorial) used to reverse engineer its operation.
