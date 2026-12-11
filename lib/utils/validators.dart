/// Validadores reutilizables para formularios
class Validators {
  /// Valida que un correo electrónico sea válido
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'El correo electrónico es requerido';
    }
    
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Ingresa un correo electrónico válido';
    }
    
    return null;
  }
  
  /// Valida que una contraseña cumpla los requisitos mínimos
  static String? validatePassword(String? value, {int minLength = 6}) {
    if (value == null || value.isEmpty) {
      return 'La contraseña es requerida';
    }
    
    if (value.length < minLength) {
      return 'La contraseña debe tener al menos $minLength caracteres';
    }
    
    return null;
  }
  
  /// Valida que un campo no esté vacío
  static String? validateRequired(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName es requerido';
    }
    return null;
  }
  
  /// Valida que un monto sea válido
  static String? validateMonto(String? value, {double? min, double? max}) {
    if (value == null || value.trim().isEmpty) {
      return 'El monto es requerido';
    }
    
    final monto = double.tryParse(value.trim());
    
    if (monto == null) {
      return 'Ingresa un monto válido';
    }
    
    if (min != null && monto < min) {
      return 'El monto debe ser al menos \$${min.toStringAsFixed(2)}';
    }
    
    if (max != null && monto > max) {
      return 'El monto no puede exceder \$${max.toStringAsFixed(2)}';
    }
    
    if (monto <= 0) {
      return 'El monto debe ser mayor a 0';
    }
    
    return null;
  }
  
  /// Valida que un número entero sea válido
  static String? validateInteger(String? value, String fieldName, {int? min, int? max}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName es requerido';
    }
    
    final number = int.tryParse(value.trim());
    
    if (number == null) {
      return 'Ingresa un número válido';
    }
    
    if (min != null && number < min) {
      return '$fieldName debe ser al menos $min';
    }
    
    if (max != null && number > max) {
      return '$fieldName no puede exceder $max';
    }
    
    return null;
  }
  
  /// Valida la longitud de un texto
  static String? validateLength(
    String? value, 
    String fieldName, {
    int? min,
    int? max,
  }) {
    if (value == null || value.isEmpty) {
      if (min != null && min > 0) {
        return '$fieldName es requerido';
      }
      return null;
    }
    
    if (min != null && value.length < min) {
      return '$fieldName debe tener al menos $min caracteres';
    }
    
    if (max != null && value.length > max) {
      return '$fieldName no puede exceder $max caracteres';
    }
    
    return null;
  }
  
  /// Valida que dos contraseñas coincidan
  static String? validatePasswordMatch(String? value, String? originalPassword) {
    if (value == null || value.isEmpty) {
      return 'Confirma tu contraseña';
    }
    
    if (value != originalPassword) {
      return 'Las contraseñas no coinciden';
    }
    
    return null;
  }
  
  /// Valida un código de invitación
  static String? validateInvitationCode(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'El código de invitación es requerido';
    }
    
    // Códigos de invitación: 8 caracteres alfanuméricos (6 en equipos antiguos)
    if (value.trim().length < 6 || value.trim().length > 8) {
      return 'El código debe tener entre 6 y 8 caracteres';
    }
    
    final codeRegex = RegExp(r'^[A-Z0-9]{6,8}$');
    if (!codeRegex.hasMatch(value.trim().toUpperCase())) {
      return 'Código inválido (solo letras y números)';
    }
    
    return null;
  }
}
