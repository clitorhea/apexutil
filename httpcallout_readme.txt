HttpCalloutUtil - Usage Guide

Purpose
  A reusable Apex utility to standardize outbound HTTP callouts using
  Named Credentials, optional auth providers, and JSON body helpers.

Key Concepts
  - Use relative endpoints with a Named Credential.
  - For absolute endpoints, pass the full URL or a callout: endpoint.
  - Use AuthProvider implementations for tokens or other auth headers.
  - Use buildJson(payload) to serialize request bodies.

Basic Examples
  GET with Named Credential:
    HttpResponse res = HttpCalloutUtil.get('My_Named_Cred', '/v1/accounts');

  POST with JSON body:
    Map<String, Object> payload = new Map<String, Object>{
        'name' => 'Acme',
        'active' => true
    };
    String body = HttpCalloutUtil.buildJson(payload);
    HttpResponse res = HttpCalloutUtil.post('My_Named_Cred', '/v1/accounts', body);

Using RequestOptions (advanced)
  HttpCalloutUtil.RequestOptions opts = new HttpCalloutUtil.RequestOptions();
  opts.method = 'POST';
  opts.namedCredential = 'My_Named_Cred';
  opts.endpoint = '/v1/accounts';
  opts.body = HttpCalloutUtil.buildJson(payload);
  opts.timeoutMs = 30000;
  opts.headers.put('X-Correlation-Id', 'abc-123');
  opts.queryParams.put('source', 'crm');
  opts.authProvider = new HttpCalloutUtil.BearerTokenAuth('token-value');
  HttpResponse res = HttpCalloutUtil.send(opts);

Custom Metadata Token Auth
  - Assumes a custom metadata type with a token field and DeveloperName.
  - Example metadata type: Api_Auth__mdt
  - Example token field: Token__c
  - Example developer name: Default

  opts.authProvider = new HttpCalloutUtil.MetadataTokenAuth(
      'Api_Auth__mdt',
      'Token__c',
      'Default'
  );

External Credential Auth Parameter (Authorization)
  - Uses a merge field that resolves to an External Credential auth parameter.
  - Useful when the External Credential provides the token via a custom header config.
  - The merge field is resolved at callout time by the Named Credential.

  opts.authProvider = new HttpCalloutUtil.ExternalCredentialHeaderAuth(
      'AccessToken__c'
  );

Notes
  - For relative endpoints, a Named Credential is required.
  - If a body is set and no Content-Type is provided, JSON is assumed.
  - deleteRequest() is the DELETE helper (Apex reserves "delete").
