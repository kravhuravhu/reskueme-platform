class MatchedPartner {
  final String partnerId;
  final String partnerName;
  final String controlRoomPhoneE164;
  final String zoneName;

  MatchedPartner({
    required this.partnerId,
    required this.partnerName,
    required this.controlRoomPhoneE164,
    required this.zoneName,
  });

  factory MatchedPartner.fromJson(Map<String, dynamic> json) {
    return MatchedPartner(
      partnerId: json['partnerId'] as String,
      partnerName: json['partnerName'] as String,
      controlRoomPhoneE164: json['controlRoomPhoneE164'] as String,
      zoneName: json['zoneName'] as String,
    );
  }
}

class CreatedIncident {
  final String incidentId;
  final String incidentType;
  final String status;
  final String callMode;
  final MatchedPartner? matchedPartner;

  CreatedIncident({
    required this.incidentId,
    required this.incidentType,
    required this.status,
    required this.callMode,
    this.matchedPartner,
  });

  factory CreatedIncident.fromJson(Map<String, dynamic> json) {
    return CreatedIncident(
      incidentId: json['incidentId'] as String,
      incidentType: json['incidentType'] as String,
      status: json['status'] as String,
      callMode: json['callMode'] as String,
      matchedPartner: json['matchedPartner'] != null
          ? MatchedPartner.fromJson(
              json['matchedPartner'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String code;
  final String message;

  ApiException(this.statusCode, this.code, this.message);

  @override
  String toString() => 'ApiException($statusCode $code): $message';
}
