String diagnosticMessageAr(String raw) {
  if (raw.startsWith('[DB_OFFLINE]')) {
    return 'فشل التحقق: لا يوجد اتصال بقاعدة البيانات.';
  }
  if (raw.startsWith('[DB_TIMEOUT]')) {
    return 'فشل التحقق: انتهت مهلة الاتصال بقاعدة البيانات.';
  }
  if (raw.startsWith('[NO_PASSWORD]')) {
    return 'فشل التحقق: لا توجد كلمة سر مخزنة في قاعدة البيانات.';
  }
  if (raw.startsWith('[COLUMN_MISSING]')) {
    return 'فشل التحقق: عمود كلمة السر غير موجود في قاعدة البيانات. طبق آخر migrations.';
  }
  if (raw.startsWith('[SCHEMA_MISMATCH]')) {
    return 'فشل التحقق: بنية جدول الاعدادات قديمة. يلزم مزامنة migrations على نفس مشروع Supabase.';
  }
  if (raw.startsWith('[DB_PERMISSION]')) {
    return 'فشل التحقق: مفتاح التطبيق الحالي لا يملك صلاحية كافية على جدول الاعدادات (RLS).';
  }
  if (raw.startsWith('[RPC_MISSING]')) {
    return 'فشل التحقق: دالة التحقق غير موجودة في قاعدة البيانات. طبّق آخر migrations.';
  }
  if (raw.startsWith('[VERIFY_ERROR_POSTGREST')) {
    return 'فشل التحقق: خطأ من قاعدة البيانات. ($raw)';
  }
  if (raw.startsWith('[WRONG_PASSWORD]')) {
    return 'فشل التحقق: كلمة السر غير صحيحة.';
  }
  if (raw.startsWith('[EMPTY_INPUT]')) {
    return 'فشل التحقق: الرجاء ادخال كلمة السر.';
  }
  if (raw.startsWith('[VERIFY_ERROR')) {
    return 'فشل التحقق: خطأ داخلي اثناء قراءة كلمة السر من قاعدة البيانات. ($raw)';
  }
  if (raw.startsWith('[SETTINGS_MISSING]')) {
    return 'فشل حفظ الاعدادات: لا يوجد سجل اعدادات في قاعدة البيانات.';
  }
  if (raw.startsWith('[SETTINGS_READ_ERROR')) {
    return 'فشل تحميل الاعدادات من قاعدة البيانات. ($raw)';
  }
  if (raw.startsWith('[SETTINGS_WRITE_ERROR')) {
    return 'فشل حفظ الاعدادات في قاعدة البيانات. ($raw)';
  }
  if (raw.startsWith('[SETTINGS_CREATE_ERROR')) {
    return 'فشل تهيئة سجل الاعدادات في قاعدة البيانات. ($raw)';
  }
  return 'فشل التحقق: حدث خطأ غير متوقع. ($raw)';
}
