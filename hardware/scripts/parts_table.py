"""PCG mic board rev 2 - the ONE part/net table (used by both schematic and PCB).
Positions are for the PCB (mm, board top-left = 0,0). LCSC codes for JLCPCB assembly."""

R0805 = ('Resistor_SMD', 'R_0805_2012Metric')
C0805 = ('Capacitor_SMD', 'C_0805_2012Metric')
C0603 = ('Capacitor_SMD', 'C_0603_1608Metric')
SOIC8 = ('Package_SO', 'SOIC-8_3.9x4.9mm_P1.27mm')
HDR6 = ('Connector_PinHeader_2.54mm', 'PinHeader_1x06_P2.54mm_Horizontal')
HDR2 = ('Connector_PinHeader_2.54mm', 'PinHeader_1x02_P2.54mm_Vertical')
HOLE = ('MountingHole', 'MountingHole_3.2mm_M3')

#        ref    fp     value                 LCSC       x     y   rot  pin->net
PARTS = [
  ('J2',  HDR2,  'MIC (elektret)',      '',        4.0, 14.73,  0, {'1': 'MIC_OUT', '2': 'GND'}),
  ('R1',  R0805, '2.2k',                'C17520', 10.0,  9.5,  90, {'1': 'VCC', '2': 'MIC_OUT'}),
  ('C3',  C0805, '1uF',                 'C28323', 11.0, 16.0,   0, {'1': 'MIC_OUT', '2': 'INP'}),
  ('R7',  R0805, '100k',                'C149504',15.5,  9.5,  90, {'1': 'VMID', '2': 'INP'}),
  ('R2',  R0805, '10k',                 'C17414', 10.5, 25.5,  90, {'1': 'VCC', '2': 'VMID'}),
  ('R3',  R0805, '10k',                 'C17414', 13.5, 25.5,  90, {'1': 'VMID', '2': 'GND'}),
  ('C4',  C0805, '10uF',                'C15850', 16.5, 25.5,  90, {'1': 'VMID', '2': 'GND'}),
  ('U1',  SOIC8, 'MCP6002T-I/SN',       'C7377',  24.0, 16.0,   0, {'1': 'VA', '2': 'INN', '3': 'INP', '4': 'GND',
                                                                       '5': 'SKP', '6': 'VB', '7': 'VB', '8': 'VCC'}),
  ('R5',  R0805, '220k',                'C17556', 22.0,  9.0,   0, {'1': 'INN', '2': 'VA'}),
  ('R4',  R0805, '10k',                 'C17414', 20.0, 23.0,  90, {'1': 'INN', '2': 'FB4'}),
  ('C5',  C0805, '10uF',                'C15850', 20.0, 28.0,  90, {'1': 'FB4', '2': 'GND'}),
  ('C1',  C0805, '100nF',               'C49678', 27.5, 10.8,   0, {'1': 'VCC', '2': 'GND'}),
  ('R8',  R0805, '8.2k',                'C17828', 31.0, 15.0,  90, {'1': 'VA', '2': 'SKX'}),
  ('R9',  R0805, '8.2k',                'C17828', 31.0, 21.5,  90, {'1': 'SKX', '2': 'SKP'}),
  ('C7',  C0603, '47nF',                'C1622',  34.0, 11.0,  90, {'1': 'SKX', '2': 'VB'}),
  ('C8',  C0805, '22nF',                'C1729',  26.5, 24.0,  90, {'1': 'SKP', '2': 'GND'}),
  ('R6',  R0805, '1k',                  'C17513', 36.5, 19.0,  90, {'1': 'VB', '2': 'ADCIN'}),
  ('C6',  C0805, '100nF',               'C49678', 36.5, 25.5,  90, {'1': 'ADCIN', '2': 'GND'}),
  ('U2',  SOIC8, 'MCP3201-CI/SN',       'C511293',42.5, 16.0,   0, {'1': 'VCC', '2': 'ADCIN', '3': 'GND', '4': 'GND',
                                                                       '5': 'CS', '6': 'MISO', '7': 'SCK', '8': 'VCC'}),
  ('C9',  C0805, '1uF',                 'C28323', 39.5, 10.8,   0, {'1': 'VCC', '2': 'GND'}),
  ('C2',  C0805, '100nF',               'C49678', 45.0, 10.8,   0, {'1': 'VCC', '2': 'GND'}),
  ('C10', C0805, '10uF',                'C15850', 44.0, 27.0,   0, {'1': 'VCC', '2': 'GND'}),
  ('J1',  HDR6,  'PMOD JB (Basys3)',    '',       48.6,  9.65,  0, {'1': 'CS', '2': '', '3': 'MISO', '4': 'SCK',
                                                                       '5': 'GND', '6': 'VCC'}),
  ('H1',  HOLE,  'M3',                  '',        5.0,  5.0,   0, {}),
  ('H2',  HOLE,  'M3',                  '',        5.0, 27.0,   0, {}),
]
