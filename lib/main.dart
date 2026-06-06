import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const TraderApp());
}

class TraderApp extends StatelessWidget {
  const TraderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'T Calculator',
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF5F5F5), // Light gray
        primaryColor: const Color(0xFF2196F3), // Blue
        textTheme: GoogleFonts.outfitTextTheme(ThemeData.light().textTheme),
        useMaterial3: true,
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      home: const CalculatorPage(),
    );
  }
}

class Instrument {
  String name;
  int lotSize;
  
  Instrument(this.name, this.lotSize);

  Map<String, dynamic> toJson() => {'name': name, 'lotSize': lotSize};
  
  factory Instrument.fromJson(Map<String, dynamic> json) => 
      Instrument(json['name'], json['lotSize']);
}

class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});

  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  // Instruments
  List<Instrument> _instruments = [
    Instrument('NIFTY', 25),
    Instrument('BANKNIFTY', 15),
    Instrument('FINNIFTY', 25),
    Instrument('MIDCPNIFTY', 50),
    Instrument('SENSEX', 10),
    Instrument('BANKEX', 15),
    Instrument('CRUDE', 100),
  ];
  
  Instrument? _selectedInstrument;
  bool _isAveragingMode = false;

  // Restore State
  Map<String, String>? _backupState;
  
  // Controllers & Focus
  final TextEditingController _priceCtrl = TextEditingController(); // Prev Price in Avg mode
  final TextEditingController _lotCountCtrl = TextEditingController(text: '1'); // Prev Lots in Avg mode
  final TextEditingController _slCtrl = TextEditingController(); // Current Price in Avg mode
  final TextEditingController _targetCtrl = TextEditingController(); // Current Lots in Avg mode
  final TextEditingController _customLotSizeCtrl = TextEditingController(); 
  
  String _activeField = 'price'; 
  
  // Basic Values
  double get _price => double.tryParse(_priceCtrl.text) ?? 0;
  int get _lotCount => int.tryParse(_lotCountCtrl.text) ?? 0;
  int get _lotSize => int.tryParse(_customLotSizeCtrl.text) ?? (_selectedInstrument?.lotSize ?? 0);
  
  // Averaging Mode Values
  double get _currentPrice => double.tryParse(_slCtrl.text) ?? 0;
  int get _currentLots => int.tryParse(_targetCtrl.text) ?? 0;
  
  double get _slPrice => double.tryParse(_slCtrl.text) ?? 0;
  double get _targetPrice => double.tryParse(_targetCtrl.text) ?? 0;

  @override
  void initState() {
    super.initState();
    _loadInstruments();
  }

  Future<void> _loadInstruments() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString('instruments');
    if (data != null) {
      final List decoded = jsonDecode(data);
      setState(() {
        _instruments = decoded.map((e) => Instrument.fromJson(e)).toList();
        _selectedInstrument = _instruments.first;
        _customLotSizeCtrl.text = _selectedInstrument!.lotSize.toString();
      });
    } else {
      setState(() {
        _selectedInstrument = _instruments.first;
        _customLotSizeCtrl.text = _selectedInstrument!.lotSize.toString();
      });
    }
  }

  Future<void> _saveInstruments() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('instruments', jsonEncode(_instruments.map((e) => e.toJson()).toList()));
  }

  void _onInstrumentChanged(Instrument inst) {
    setState(() {
      _selectedInstrument = inst;
      _customLotSizeCtrl.text = inst.lotSize.toString();
      _activeField = 'price'; 
    });
  }

  void _onKeyPair(String value) {
    if (value == 'RESET') {
      _clearAll();
      return;
    }

    final ctrl = _getActiveController();
    if (value == 'CLEAR') {
      if (ctrl.text.isNotEmpty) {
        ctrl.text = ctrl.text.substring(0, ctrl.text.length - 1);
      }
    } else if (value == '.') {
      if (!ctrl.text.contains('.')) {
        ctrl.text += value;
      }
    } else if (value == 'Next') {
      _cycleField();
    } else {
      ctrl.text += value;
    }
    setState(() {}); 
  }

  void _incrementLots() {
     int current = int.tryParse(_lotCountCtrl.text) ?? 0;
     setState(() {
       _lotCountCtrl.text = (current + 1).toString();
     });
  }

  void _decrementLots() {
     int current = int.tryParse(_lotCountCtrl.text) ?? 0;
     if (current > 0) {
       setState(() {
         _lotCountCtrl.text = (current - 1).toString();
       });
     }
  }

  void _restoreLast() {
    if (_backupState != null) {
      setState(() {
        if (_backupState!['mode'] == 'avg') {
           _isAveragingMode = true;
        } else {
           _isAveragingMode = false;
        }

        _priceCtrl.text = _backupState!['price']!;
        _lotCountCtrl.text = _backupState!['lots']!;
        _slCtrl.text = _backupState!['sl']!;
        _targetCtrl.text = _backupState!['target']!;
        _activeField = _backupState!['active']!;
        // Optional: clear backup or keep it? Keeping it enables multiple restores which is fine.
      });
    }
  }

  void _setFocus(String id) {
    setState(() {
      _activeField = id;
    });
  }

  void _clearAll() {
    setState(() {
      // Only backup if there is something to backup
      if (_priceCtrl.text.isNotEmpty || _slCtrl.text.isNotEmpty || _targetCtrl.text.isNotEmpty) {
        _backupState = {
          'price': _priceCtrl.text,
          'lots': _lotCountCtrl.text,
          'sl': _slCtrl.text,
          'target': _targetCtrl.text,
          'active': _activeField,
          'mode': _isAveragingMode ? 'avg' : 'trade',
        };
      }

      _priceCtrl.clear();
      _lotCountCtrl.text = _isAveragingMode ? '' : '1';
      _slCtrl.clear();
      _targetCtrl.clear();
      _activeField = 'price';
    });
  }

  void _clearField(String id) {
    setState(() {
      switch (id) {
        case 'price': _priceCtrl.clear(); break;
        case 'lots': _lotCountCtrl.clear(); break;
        case 'sl': _slCtrl.clear(); break;
        case 'target': _targetCtrl.clear(); break;
      }
    });
  }

  TextEditingController _getActiveController() {
    switch (_activeField) {
      case 'price': return _priceCtrl;
      case 'lots': return _lotCountCtrl;
      case 'sl': return _slCtrl;
      case 'target': return _targetCtrl;
      case 'customLot': return _customLotSizeCtrl;
      default: return _priceCtrl;
    }
  }

  void _cycleField() {
    setState(() {
      if (_activeField == 'price') _activeField = 'lots';
      else if (_activeField == 'lots') _activeField = 'sl';
      else if (_activeField == 'sl') _activeField = 'target';
      else if (_activeField == 'target') _activeField = 'price';
    });
  }

  void _showReorderDialog() {
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('Rearrange Instruments', style: TextStyle(color: Colors.white)),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: ReorderableListView.builder(
              itemCount: _instruments.length,
              onReorder: (oldIndex, newIndex) {
                setState(() {
                  if (newIndex > oldIndex) newIndex -= 1;
                  final item = _instruments.removeAt(oldIndex);
                  _instruments.insert(newIndex, item);
                });
                setDialogState(() {});
                _saveInstruments();
              },
              itemBuilder: (context, index) {
                final inst = _instruments[index];
                return ListTile(
                  key: ValueKey(inst.name + index.toString()),
                  title: Text(inst.name, style: const TextStyle(color: Colors.white)),
                  leading: const Icon(Icons.drag_handle, color: Colors.white54),
                  tileColor: _selectedInstrument == inst ? Colors.blue.withOpacity(0.2) : null,
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('DONE', style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showInstrumentDialog([Instrument? inst]) {
    final nameCtrl = TextEditingController(text: inst?.name ?? '');
    final lotCtrl = TextEditingController(text: inst?.lotSize.toString() ?? '');
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Text(inst == null ? 'Add Instrument' : 'Edit ${inst.name}', style: const TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Name (e.g. NIFTY)', labelStyle: TextStyle(color: Colors.white60)),
              style: const TextStyle(color: Colors.white),
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: lotCtrl,
              decoration: const InputDecoration(labelText: 'Lot Size', labelStyle: TextStyle(color: Colors.white60)),
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
        actions: [
          if (inst != null) 
            TextButton(
              onPressed: () {
                setState(() {
                  _instruments.remove(inst);
                  if (_selectedInstrument == inst) _selectedInstrument = _instruments.isNotEmpty ? _instruments.first : null;
                });
                _saveInstruments();
                Navigator.pop(context);
              },
              child: const Text('DELETE', style: TextStyle(color: Colors.redAccent)),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.isEmpty || lotCtrl.text.isEmpty) return;
              final lot = int.tryParse(lotCtrl.text) ?? 1;
              setState(() {
                if (inst != null) {
                  inst.name = nameCtrl.text.toUpperCase();
                  inst.lotSize = lot;
                  // Sync if this is the active instrument
                  if (_selectedInstrument == inst) {
                    _customLotSizeCtrl.text = lot.toString();
                  }
                } else {
                  _instruments.add(Instrument(nameCtrl.text.toUpperCase(), lot));
                }
              });
              _saveInstruments();
              Navigator.pop(context);
            },
            child: const Text('SAVE'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedInstrument == null && _instruments.isNotEmpty) {
      _selectedInstrument = _instruments.first;
    }

    // --- CALCULATION LOGIC ---
    double margin = 0;
    double? riskAmount;
    double? rewardAmount;
    String rrRatio = '-';
    String resultLable1 = 'CAPITAL REQUIRED';
    String resultValue1 = '₹ 0';
    String resultLable2 = 'MAX LOSS';
    String resultValue2 = '-';
    String resultLable3 = 'NET PROFIT';
    String resultValue3 = '-';
    String resultLable4 = 'R:R RATIO';
    String resultValue4 = '-';
    
    // Points
    String? slPointsDisplay;
    String? targetPointsDisplay;

    Color resultColor2 = Colors.redAccent;
    Color resultColor3 = const Color(0xFF1B5E20); // Dark Green

    if (!_isAveragingMode) {
      // Normal Mode
      final totalQty = _lotCount * _lotSize;
      margin = _price * totalQty;
      resultValue1 = NumberFormat.currency(symbol: '₹', decimalDigits: 0, locale: 'en_IN').format(margin);
      
      if (_slPrice > 0) {
        if (_slPrice >= _price && _price > 0) {
           resultValue2 = 'INVALID SL';
           slPointsDisplay = null;
        } else if (_price > 0) {
           final diff = (_price - _slPrice).abs();
           riskAmount = diff * totalQty;
           resultValue2 = '-${NumberFormat.currency(symbol: '', decimalDigits: 0, locale: 'en_IN').format(riskAmount)}';
           
           // Show full points
           slPointsDisplay = '${diff % 1 == 0 ? diff.toInt() : diff.toStringAsFixed(2)} points'; 
        }
      }
      
      if (_targetPrice > 0) {
        if (_targetPrice <= _price && _price > 0) {
           resultValue3 = 'INVALID TARGET';
           targetPointsDisplay = null;
        } else if (_price > 0) {
           final diff = (_targetPrice - _price).abs();
           rewardAmount = diff * totalQty;
           resultValue3 = '+${NumberFormat.currency(symbol: '', decimalDigits: 0, locale: 'en_IN').format(rewardAmount)}';
           
           // Show full points
           targetPointsDisplay = '${diff % 1 == 0 ? diff.toInt() : diff.toStringAsFixed(2)} points';
        }
      }

      if (riskAmount != null && rewardAmount != null && riskAmount > 0) {
        final ratio = rewardAmount / riskAmount;
        resultValue4 = '1:${ratio.toStringAsFixed(1)}';
      }
    } else {
      // Averaging Mode
      // User Logic: (P1*L1 + P2*L2) / (L1+L2)
      final totalLots = _lotCount + _currentLots;
      if (totalLots > 0) {
        final avgPrice = ((_price * _lotCount) + (_currentPrice * _currentLots)) / totalLots;
        final totalQty = totalLots * _lotSize;
        
        resultLable1 = 'NEW AVG PRICE';
        resultValue1 = avgPrice.toStringAsFixed(2);
        
        resultLable2 = 'TOTAL LOTS';
        resultValue2 = totalLots.toString();
        resultColor2 = Colors.white;
        
        resultLable3 = 'TOTAL QUANTITY';
        resultValue3 = totalQty.toString();
        resultColor3 = Colors.white;
        
        resultLable4 = 'TOTAL VALUE';
        resultValue4 = NumberFormat.compact(locale: 'en_IN').format(avgPrice * totalQty);
      }
    }

    return Scaffold(
      body: Column(
        children: [
          // 1. Selector & Mode Section
          Container(
            padding: const EdgeInsets.only(top: 40, bottom: 5),
            color: Colors.white,
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      ..._instruments.map((inst) {
                        final isSelected = _selectedInstrument == inst;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => _onInstrumentChanged(inst),
                            onLongPress: () => _showInstrumentDialog(inst),
                            child: AnimatedContainer(
                              duration: 200.ms,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: isSelected ? const Color(0xFF2196F3) : Colors.grey[200],
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSelected ? Colors.transparent : Colors.grey[300]!,
                                ),
                              ),
                              child: Text(
                                inst.name,
                                style: TextStyle(
                                  color: isSelected ? Colors.white : Colors.black87,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _showReorderDialog,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.sort, color: Colors.black87, size: 20),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => _showInstrumentDialog(),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.add, color: Colors.black87, size: 20),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 2. Main Calc Display
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(16),
              child: ListView( 
                padding: EdgeInsets.zero,
                children: [
                  const SizedBox(height: 8),
                  // Row 1
                  Row(
                    children: [
                      Expanded(
                        child: _buildInputField(
                          label: _isAveragingMode ? 'Prev Buy Price' : 'Price',
                          id: 'price',
                          value: _priceCtrl.text,
                          hint: '0.00',
                          color: _isAveragingMode ? Colors.orange[700]! : Colors.black87,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildInputField(
                          label: _isAveragingMode ? 'Prev Lots' : 'Lots (x$_lotSize)',
                          id: 'lots',
                          value: _lotCountCtrl.text,
                          hint: '0',
                          suffix: _isAveragingMode ? null : 'Qty: ${_lotCount * _lotSize}',
                          color: _isAveragingMode ? Colors.orange[700]! : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  
                  // Row 2
                  Row(
                    children: [
                      Expanded(
                        child: _buildInputField(
                          label: _isAveragingMode ? 'Current Price' : 'Stop Loss',
                          id: 'sl',
                          value: _slCtrl.text,
                          hint: '0.00',
                          color: _isAveragingMode ? const Color(0xFF2196F3) : Colors.red[700]!,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildInputField(
                          label: _isAveragingMode ? 'New Lot Size' : 'Target',
                          id: 'target',
                          value: _targetCtrl.text,
                          hint: '0',
                          color: _isAveragingMode ? const Color(0xFF2196F3) : Colors.green[700]!,
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 10),
                  
                  // Results Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _isAveragingMode 
                          ? [Colors.orange[50]!, Colors.orange[100]!]
                          : [Colors.blue[50]!, Colors.blue[100]!],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(resultLable1, 
                          style: TextStyle(color: Colors.grey[600], fontSize: 12, letterSpacing: 1),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          resultValue1,
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 20),
                        
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildResultItem(resultLable2, resultValue2, resultColor2, slPointsDisplay),
                            Container(width: 1, height: 30, color: Colors.white10),
                            _buildResultItem(resultLable3, resultValue3, resultColor3, targetPointsDisplay),
                            Container(width: 1, height: 30, color: Colors.white10),
                            _buildResultItem(resultLable4, resultValue4, Colors.indigoAccent),
                          ],
                        ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.1, end: 0),
                ],
              ),
            ),
          ),

          // 3. Custom Keypad
          Container(
            padding: const EdgeInsets.only(bottom: 20, top: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(30),
                topRight: Radius.circular(30),
              ),
            ),
            child: Column(
              children: [
                // Mode Toggle Switch
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _isAveragingMode ? 'MODE: AVERAGING' : 'MODE: TRADING',
                          style: TextStyle(
                            color: _isAveragingMode ? Colors.orange[700] : Colors.blue[700],
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        Transform.scale(
                          scale: 0.8,
                          child: Switch(
                            value: _isAveragingMode,
                            activeColor: Colors.orange[700],
                            onChanged: (val) {
                              setState(() {
                                _isAveragingMode = val;
                                _priceCtrl.clear();
                                _lotCountCtrl.text = val ? '' : '1';
                                _slCtrl.clear();
                                _targetCtrl.clear();
                                _activeField = 'price';
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                         GestureDetector(
                           onTap: _backupState != null ? _restoreLast : null,
                           child: Container(
                             padding: const EdgeInsets.all(6),
                             decoration: BoxDecoration(
                               color: _backupState != null ? Colors.orange[100] : Colors.grey[200],
                               shape: BoxShape.circle,
                             ),
                             child: Icon(Icons.restore, size: 20, color: _backupState != null ? Colors.orange[700] : Colors.grey[400]),
                           ),
                         ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _key('1'), _key('2'), _key('3'), _actionKey('CLEAR', Colors.orange[100]!, Colors.orange[700]!),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _key('4'), _key('5'), _key('6'), _actionKey('RESET', Colors.red[100]!, Colors.red[700]!),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _key('7'), _key('8'), _key('9'), _key('.'),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _key('00'), _key('0'), 
                    GestureDetector(
                      onTap: () => _onKeyPair('Next'),
                      child: Container(
                        width: 160,
                        height: 60,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2196F3),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF2196F3).withOpacity(0.3),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            )
                          ],
                        ),
                        child: const Center(
                          child: Text(
                            'NEXT',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required String label, 
    required String id, 
    required String value, 
    required String hint, 
    String? suffix,
    Color color = Colors.white,
  }) {
    final isActive = _activeField == id;
    
    return GestureDetector(
      onTap: () {
        setState(() {
          _activeField = id;
        });
      },
      child: AnimatedContainer(
        duration: 200.ms,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isActive ? Colors.grey[200] : Colors.grey[100],
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isActive ? color : Colors.grey[300]!,
            width: 1.5,
          ),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 11)),
                    if (suffix != null)
                       Text(suffix, style: TextStyle(color: Colors.grey[600], fontSize: 10)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  value.isEmpty ? hint : value,
                  style: TextStyle(
                    fontSize: 22, 
                    fontWeight: FontWeight.w600,
                    color: value.isEmpty ? Colors.grey[400] : color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
            
            // Lots +/- Buttons
            if (id == 'lots')
              Positioned(
                right: 0,
                bottom: 2,
                child: Row(
                  children: [
                     GestureDetector(
                       onTap: _decrementLots,
                       child: Container(
                         padding: const EdgeInsets.all(4),
                         margin: const EdgeInsets.only(right: 4),
                         decoration: BoxDecoration(
                           color: Colors.grey[300],
                           borderRadius: BorderRadius.circular(4),
                         ),
                         child: const Icon(Icons.remove, size: 16, color: Colors.black87),
                       ),
                     ),
                     GestureDetector(
                       onTap: _incrementLots,
                       child: Container(
                         padding: const EdgeInsets.all(4),
    
                         decoration: BoxDecoration(
                           color: Colors.grey[300],
                           borderRadius: BorderRadius.circular(4),
                         ),
                         child: const Icon(Icons.add, size: 16, color: Colors.black87),
                       ),
                     ),
                     const SizedBox(width: 8),
                  ],
                ),
              ),

            if (value.isNotEmpty && id != 'lots') // Don't show X for lots if we have +/- buttons, or show both?
              // The X might conflict with the +/- buttons. 
              // Let's keep X but maybe move it or ensure it doesn't overlap excessively.
              // Logic: Generally Lots are small numbers, space exists.
              Positioned(
                right: -12,
                bottom: -12,
                child: IconButton(
                  icon: const Icon(Icons.close, size: 14, color: Colors.grey),
                  onPressed: () => _clearField(id),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultItem(String label, String value, Color color, [String? points]) {
    return Column(
      children: [
        if (points != null) 
           Padding(
             padding: const EdgeInsets.only(bottom: 2.0),
             child: Text(points, style: TextStyle(color: Colors.grey[700], fontSize: 13, fontWeight: FontWeight.bold)),
           ),
        Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _key(String label) {
    return GestureDetector(
      onTap: () => _onKeyPair(label),
      child: Container(
        width: 75,
        height: 60,
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(18),
        ),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500, color: Colors.black87),
          ),
        ),
      ),
    );
  }

  Widget _actionKey(String label, Color bg, Color text) {
     return GestureDetector(
      onTap: () => _onKeyPair(label),
      child: Container(
        width: 75,
        height: 60,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: text),
          ),
        ),
      ),
    );
  }
}
