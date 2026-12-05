import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/language_service.dart';
import '../../widgets/admin_premium.dart';

class AddStudent extends StatefulWidget {
  const AddStudent({super.key});

  @override
  State<AddStudent> createState() => _AddStudentState();
}

class _AddStudentState extends State<AddStudent> {
  final _formKey = GlobalKey<FormState>();
  final _client = Supabase.instance.client;
  bool _isLoading = false;

  final _fullName = TextEditingController();
  final _age = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _fatherName = TextEditingController();
  final _fatherPhone = TextEditingController();
  final _motherName = TextEditingController();
  final _motherPhone = TextEditingController();
  final _guardianPhone = TextEditingController();
  final _teacherName = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  String _section = 'sub-junior';

  @override
  void dispose() {
    _fullName.dispose();
    _age.dispose();
    _email.dispose();
    _phone.dispose();
    _fatherName.dispose();
    _fatherPhone.dispose();
    _motherName.dispose();
    _motherPhone.dispose();
    _guardianPhone.dispose();
    _teacherName.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _addStudent() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      await _client.from('students').insert({
        'full_name': _fullName.text.trim(),
        'age': int.tryParse(_age.text.trim()) ?? 0,
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'father_name': _fatherName.text.trim(),
        'father_phone': _fatherPhone.text.trim(),
        'mother_name': _motherName.text.trim(),
        'mother_phone': _motherPhone.text.trim(),
        'guardian_phone': _guardianPhone.text.trim(),
        'teacher_name': _teacherName.text.trim(),
        'username': _username.text.trim(),
        'password': _password.text.trim(),
        'section': _section,
        'status': 'active',
      });

      if (!mounted) return;
      adminSnack(context, 'Student added successfully!', Canaan.teal);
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
        appBar: adminAppBar(tr('act_add_student')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AdminHeader(
                  icon: Icons.school_rounded,
                  title: 'Add Student',
                  subtitle: 'Enter the student details below.',
                  accent: Canaan.royal,
                ),
                const SizedBox(height: 16),
                SectionTitle(tr('frm_student_info'), accent: Canaan.royal),
                const SizedBox(height: 12),
                AdminCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      fieldLabel(tr('frm_full_name')),
                      _field(_fullName, tr('frm_full_name'), Icons.person_rounded),
                      const SizedBox(height: 12),
                      fieldLabel(tr('frm_age')),
                      _field(_age, tr('frm_age'), Icons.cake_rounded, keyboardType: TextInputType.number),
                      const SizedBox(height: 12),
                      fieldLabel(tr('frm_email')),
                      _field(_email, tr('frm_email'), Icons.email_rounded, keyboardType: TextInputType.emailAddress),
                      const SizedBox(height: 12),
                      fieldLabel(tr('frm_mobile')),
                      _field(_phone, tr('frm_mobile_number'), Icons.phone_rounded, keyboardType: TextInputType.phone),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionTitle(tr('frm_parent_info'), accent: Canaan.warning),
                const SizedBox(height: 12),
                AdminCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      fieldLabel(tr('frm_father_name')),
                      _field(_fatherName, tr('frm_father_name'), Icons.person_rounded),
                      const SizedBox(height: 12),
                      fieldLabel(tr('frm_father_phone')),
                      _field(_fatherPhone, tr('frm_father_phone'), Icons.phone_rounded, keyboardType: TextInputType.phone),
                      const SizedBox(height: 12),
                      fieldLabel(tr('frm_mother_name')),
                      _field(_motherName, tr('frm_mother_name'), Icons.person_rounded),
                      const SizedBox(height: 12),
                      fieldLabel(tr('frm_mother_phone')),
                      _field(_motherPhone, tr('frm_mother_phone'), Icons.phone_rounded, keyboardType: TextInputType.phone),
                      const SizedBox(height: 12),
                      fieldLabel(tr('frm_guardian_phone')),
                      _field(_guardianPhone, tr('frm_guardian_phone'), Icons.phone_rounded, keyboardType: TextInputType.phone),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionTitle(tr('frm_account_details'), accent: Canaan.purple),
                const SizedBox(height: 12),
                AdminCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      fieldLabel(tr('frm_teacher_name')),
                      _field(_teacherName, tr('frm_teacher_name'), Icons.school_rounded),
                      const SizedBox(height: 12),
                      fieldLabel(tr('frm_username')),
                      _field(_username, tr('frm_username'), Icons.person_outline_rounded),
                      const SizedBox(height: 12),
                      fieldLabel(tr('frm_password')),
                      _field(_password, tr('frm_password'), Icons.lock_rounded),
                      const SizedBox(height: 12),
                      fieldLabel(tr('frm_section')),
                      _dropdownSection(),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                AdminPrimaryButton(
                  label: tr('act_add_student'),
                  icon: Icons.person_add_rounded,
                  loading: _isLoading,
                  onPressed: _addStudent,
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController controller, String hint, IconData icon, {TextInputType keyboardType = TextInputType.text}) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      style: Canaan.text(14),
      decoration: adminFieldDecoration(
        hint: hint,
        prefixIcon: Icon(icon, color: Canaan.royal, size: 20),
      ),
      validator: (v) => v == null || v.isEmpty ? tr('c_required') : null,
    );
  }

  Widget _dropdownSection() {
    return DropdownButtonFormField<String>(
      initialValue: _section,
      decoration: adminFieldDecoration(
        hint: tr('frm_section'),
        prefixIcon: const Icon(Icons.class_rounded, color: Canaan.royal, size: 20),
      ),
      style: Canaan.text(14),
      dropdownColor: Colors.white,
      items: const [
        DropdownMenuItem(value: 'sub-junior', child: Text('Sub Junior')),
        DropdownMenuItem(value: 'junior', child: Text('Junior')),
        DropdownMenuItem(value: 'senior', child: Text('Senior')),
      ],
      onChanged: (v) => setState(() => _section = v!),
    );
  }
}
