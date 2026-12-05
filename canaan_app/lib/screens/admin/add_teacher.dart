import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/language_service.dart';
import '../../widgets/admin_premium.dart';

/// Admin → Teachers → Add Teacher.
///
/// Matches the provided design: PERSONAL INFORMATION +
/// LOGIN CREDENTIALS sections, Cancel / Add Teacher actions.
class AddTeacher extends StatefulWidget {
  const AddTeacher({super.key});

  @override
  State<AddTeacher> createState() => _AddTeacherState();
}

class _AddTeacherState extends State<AddTeacher> {
  final _formKey = GlobalKey<FormState>();
  final _client = Supabase.instance.client;

  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _age = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();

  String _section = 'sub-junior';
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _phone.dispose();
    _age.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  String _prettySection(String value) {
    if (value == 'sub-junior') return tr('sec_sub_full');
    return value[0].toUpperCase() + value.substring(1);
  }

  Future<void> _addTeacher() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      await _client.from('teachers').insert({
        'full_name': _fullName.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'age': int.tryParse(_age.text.trim()) ?? 0,
        'section': _section,
        'username': _username.text.trim(),
        'password': _password.text.trim(),
        'status': 'active',
      });
      if (!mounted) return;
      adminSnack(context, tr('lbl_teacher_updated'), Canaan.teal);
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      adminSnack(context, 'Error: $e', Canaan.danger);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LangBuilder(
      builder: (_) => Scaffold(
        backgroundColor: Canaan.bg,
        appBar: adminAppBar(tr('act_add_teacher')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AdminHeader(
                  icon: Icons.co_present_rounded,
                  title: 'Add Teacher',
                  subtitle: 'Enter the teacher details below.',
                  accent: Canaan.royal,
                ),
                const SizedBox(height: 16),
                const SectionTitle('PERSONAL INFORMATION'),
                const SizedBox(height: 12),
                AdminCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label(tr('frm_full_name')),
                      _field(_fullName, tr('ph_david_williams')),
                      const SizedBox(height: 14),
                      _label(tr('frm_email_address')),
                      _field(_email, tr('ph_david_email'),
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                        if (v == null || v.trim().isEmpty) return tr('c_required');
                        if (!v.contains('@')) return tr('c_enter_valid_email');
                        return null;
                      }),
                      const SizedBox(height: 14),
                      _label(tr('frm_mobile_number')),
                      _field(_phone, tr('ph_phone'),
                          keyboardType: TextInputType.phone),
                      const SizedBox(height: 14),
                      _label(tr('frm_age')),
                      _field(_age, tr('ph_age_30'),
                          keyboardType: TextInputType.number),
                      const SizedBox(height: 14),
                      _label(tr('frm_section')),
                      _sectionDropdown(),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const SectionTitle('LOGIN CREDENTIALS'),
                const SizedBox(height: 12),
                AdminCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label(tr('frm_username')),
                      _field(_username, tr('ph_unique_username')),
                      const SizedBox(height: 14),
                      _label(tr('frm_password')),
                      _passwordField(),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Canaan.warningTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Canaan.warning.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.warning_amber_rounded,
                                color: Canaan.warning, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                tr('ph_teacher_credentials'),
                                style: Canaan.text(12.5, color: Canaan.amberDark),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: AdminOutlineButton(
                        label: tr('c_cancel'),
                        color: Canaan.ink,
                        onPressed:
                            _isLoading ? null : () => Navigator.pop(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: AdminPrimaryButton(
                        label: tr('act_add_teacher'),
                        icon: Icons.person_add_rounded,
                        loading: _isLoading,
                        color: Canaan.warning,
                        onPressed: _addTeacher,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          text: text,
          style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Canaan.ink),
          children: [
            TextSpan(
              text: ' *',
              style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Canaan.danger),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String hint, {
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      style: Canaan.text(14),
      decoration: adminFieldDecoration(hint: hint),
      validator: validator ??
          (v) => v == null || v.trim().isEmpty ? tr('c_required') : null,
    );
  }

  Widget _sectionDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _section,
      style: Canaan.text(14),
      decoration: adminFieldDecoration(),
      dropdownColor: Colors.white,
      items: const [
        DropdownMenuItem(value: 'sub-junior', child: Text('Sub Junior')),
        DropdownMenuItem(value: 'junior', child: Text('Junior')),
        DropdownMenuItem(value: 'senior', child: Text('Senior')),
      ],
      selectedItemBuilder: (context) => ['sub-junior', 'junior', 'senior']
          .map((v) => Text(tr('sec_sub_full'),
              style: Canaan.text(14)))
          .toList(),
      onChanged: (v) => setState(() => _section = v!),
    );
  }

  Widget _passwordField() {
    return TextFormField(
      controller: _password,
      obscureText: _obscurePassword,
      style: Canaan.text(14),
      decoration: adminFieldDecoration(hint: tr('ph_min_6_chars')).copyWith(
        suffixIcon: IconButton(
          icon: Icon(
            _obscurePassword
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            color: Canaan.muted,
            size: 22,
          ),
          onPressed: () =>
              setState(() => _obscurePassword = !_obscurePassword),
        ),
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return tr('c_required');
        if (v.trim().length < 6) return tr('c_min_6_chars');
        return null;
      },
    );
  }
}
