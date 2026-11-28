class ApiResponse<T> {
  const ApiResponse({
    required this.success,
    required this.message,
    required this.data,
    this.meta = const {},
  });
  final bool success;
  final String message;
  final T data;
  final Map<String, dynamic> meta;
  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Object?) decode,
  ) => ApiResponse(
    success: json['success'] == true,
    message: json['message']?.toString() ?? '',
    data: decode(json['data']),
    meta: (json['meta'] as Map?)?.cast<String, dynamic>() ?? const {},
  );
}
