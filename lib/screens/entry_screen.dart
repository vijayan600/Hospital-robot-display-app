import 'package:flutter/material.dart';

class EntryScreen extends StatefulWidget {
  final Widget nextScreen;
  const EntryScreen({super.key, required this.nextScreen});

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String? _errorText;
  bool _isChecking = false;

  static const String _correctPassword = 'mtsrbc';
  static const Color hackGreen = Color(0xFF39FF14);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).requestFocus(_focusNode);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _isChecking = true);

    Future.delayed(const Duration(milliseconds: 400), () {
      if (_controller.text.trim() == _correctPassword) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => widget.nextScreen),
        );
      } else {
        setState(() {
          _errorText = 'ACCESS DENIED';
          _isChecking = false;
        });
        _controller.clear();
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) setState(() => _errorText = null);
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '> SYSTEM LOCKED',
                style: TextStyle(
                  color: hackGreen.withOpacity(0.8),
                  fontFamily: 'monospace',
                  fontSize: 13,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 40),
              Container(
                decoration: BoxDecoration(
                  color: Colors.black,
                  border: Border.all(color: hackGreen, width: 1.5),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  obscureText: true,
                  obscuringCharacter: '•',
                  textAlign: TextAlign.center,
                  cursorColor: hackGreen,
                  style: TextStyle(
                    color: hackGreen,
                    fontFamily: 'monospace',
                    fontSize: 20,
                    letterSpacing: 6,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 16),
                    hintText: 'ENTER KEY',
                    hintStyle: TextStyle(
                      color: Color(0x5539FF14),
                      fontFamily: 'monospace',
                      letterSpacing: 3,
                    ),
                  ),
                  onSubmitted: (_) => _submit(),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 20,
                child: _errorText != null
                    ? Text(
                        _errorText!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontFamily: 'monospace',
                          letterSpacing: 2,
                          fontSize: 13,
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 30),
              GestureDetector(
                onTap: _isChecking ? null : _submit,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: hackGreen.withOpacity(0.6)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: _isChecking
                      ? SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                            color: hackGreen,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'AUTHENTICATE',
                          style: TextStyle(
                            color: hackGreen,
                            fontFamily: 'monospace',
                            letterSpacing: 3,
                            fontSize: 13,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}