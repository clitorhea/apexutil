public with sharing class HttpCalloutUtil {
    public class RequestOptions {
        public String method;
        public String namedCredential;
        public String endpoint;
        public String body;
        public Integer timeoutMs;
        public Map<String, String> headers = new Map<String, String>();
        public Map<String, String> queryParams = new Map<String, String>();
        public AuthProvider authProvider;
    }

    public interface AuthProvider {
        void apply(HttpRequest req);
    }

    public class BearerTokenAuth implements AuthProvider {
        private final String token;
        private final String headerName;
        private final String prefix;

        public BearerTokenAuth(String token) {
            this(token, 'Authorization', 'Bearer ');
        }

        public BearerTokenAuth(String token, String headerName, String prefix) {
            this.token = token;
            this.headerName = String.isBlank(headerName) ? 'Authorization' : headerName;
            this.prefix = prefix == null ? '' : prefix;
        }

        public void apply(HttpRequest req) {
            if (String.isBlank(token)) {
                throw new CalloutConfigException('Bearer token is blank.');
            }
            req.setHeader(headerName, prefix + token);
        }
    }

    public class MetadataTokenAuth implements AuthProvider {
        private final String metadataType;
        private final String tokenField;
        private final String developerName;
        private final String headerName;
        private final String prefix;

        public MetadataTokenAuth(String metadataType, String tokenField, String developerName) {
            this(metadataType, tokenField, developerName, 'Authorization', 'Bearer ');
        }

        public MetadataTokenAuth(
            String metadataType,
            String tokenField,
            String developerName,
            String headerName,
            String prefix
        ) {
            this.metadataType = metadataType;
            this.tokenField = tokenField;
            this.developerName = developerName;
            this.headerName = String.isBlank(headerName) ? 'Authorization' : headerName;
            this.prefix = prefix == null ? '' : prefix;
        }

        public void apply(HttpRequest req) {
            String token = resolveToken();
            req.setHeader(headerName, prefix + token);
        }

        private String resolveToken() {
            if (String.isBlank(metadataType) || String.isBlank(tokenField) || String.isBlank(developerName)) {
                throw new CalloutConfigException('Metadata token configuration is incomplete.');
            }
            String cacheKey = metadataType + ':' + developerName + ':' + tokenField;
            if (METADATA_TOKEN_CACHE.containsKey(cacheKey)) {
                return METADATA_TOKEN_CACHE.get(cacheKey);
            }
            String soql =
                'SELECT ' + tokenField +
                ' FROM ' + metadataType +
                ' WHERE DeveloperName = :developerName' +
                ' LIMIT 1';
            List<SObject> rows = Database.query(soql);
            if (rows.isEmpty()) {
                throw new CalloutConfigException('No custom metadata row found for ' + metadataType + '.' + developerName);
            }
            String token = (String) rows[0].get(tokenField);
            if (String.isBlank(token)) {
                throw new CalloutConfigException('Token field is blank for ' + metadataType + '.' + developerName);
            }
            METADATA_TOKEN_CACHE.put(cacheKey, token);
            return token;
        }
    }

    public class ExternalCredentialHeaderAuth implements AuthProvider {
        private final String authParameter;
        private final String headerName;
        private final String prefix;

        public ExternalCredentialHeaderAuth(String authParameter) {
            this(authParameter, 'Authorization', 'Bearer ');
        }

        public ExternalCredentialHeaderAuth(String authParameter, String headerName, String prefix) {
            this.authParameter = authParameter;
            this.headerName = String.isBlank(headerName) ? 'Authorization' : headerName;
            this.prefix = prefix == null ? '' : prefix;
        }

        public void apply(HttpRequest req) {
            if (String.isBlank(authParameter)) {
                throw new CalloutConfigException('External Credential auth parameter is blank.');
            }
            String mergeField = '{!$Credential.' + authParameter + '}';
            req.setHeader(headerName, prefix + mergeField);
        }
    }

    public class CalloutConfigException extends Exception {}

    private static final Map<String, String> METADATA_TOKEN_CACHE = new Map<String, String>();

    public static HttpResponse send(RequestOptions options) {
        if (options == null) {
            throw new CalloutConfigException('RequestOptions is required.');
        }
        if (String.isBlank(options.method)) {
            throw new CalloutConfigException('HTTP method is required.');
        }
        if (String.isBlank(options.endpoint)) {
            throw new CalloutConfigException('Endpoint is required.');
        }

        HttpRequest req = new HttpRequest();
        req.setMethod(options.method.toUpperCase());
        req.setEndpoint(buildEndpoint(options));
        if (options.timeoutMs != null) {
            req.setTimeout(options.timeoutMs);
        }
        applyHeaders(req, options.headers);
        if (!options.queryParams.isEmpty()) {
            req.setEndpoint(appendQueryParams(req.getEndpoint(), options.queryParams));
        }
        if (options.body != null) {
            req.setBody(options.body);
            if (!options.headers.containsKey('Content-Type')) {
                req.setHeader('Content-Type', 'application/json; charset=UTF-8');
            }
        }
        if (options.authProvider != null) {
            options.authProvider.apply(req);
        }

        Http http = new Http();
        return http.send(req);
    }

    public static HttpResponse get(String namedCredential, String endpoint) {
        return send(buildOptions('GET', namedCredential, endpoint, null));
    }

    public static HttpResponse post(String namedCredential, String endpoint, String body) {
        return send(buildOptions('POST', namedCredential, endpoint, body));
    }

    public static HttpResponse put(String namedCredential, String endpoint, String body) {
        return send(buildOptions('PUT', namedCredential, endpoint, body));
    }

    public static HttpResponse patch(String namedCredential, String endpoint, String body) {
        return send(buildOptions('PATCH', namedCredential, endpoint, body));
    }

    public static HttpResponse deleteRequest(String namedCredential, String endpoint) {
        return send(buildOptions('DELETE', namedCredential, endpoint, null));
    }

    public static String buildJson(Object payload) {
        if (payload == null) {
            throw new CalloutConfigException('Payload is required.');
        }
        return JSON.serialize(payload);
    }

    private static RequestOptions buildOptions(String method, String namedCredential, String endpoint, String body) {
        RequestOptions options = new RequestOptions();
        options.method = method;
        options.namedCredential = namedCredential;
        options.endpoint = endpoint;
        options.body = body;
        return options;
    }

    private static void applyHeaders(HttpRequest req, Map<String, String> headers) {
        if (headers == null) {
            return;
        }
        for (String key : headers.keySet()) {
            req.setHeader(key, headers.get(key));
        }
    }

    private static String buildEndpoint(RequestOptions options) {
        String endpoint = options.endpoint;
        if (endpoint.startsWith('http://') || endpoint.startsWith('https://') || endpoint.startsWith('callout:')) {
            return endpoint;
        }
        if (String.isBlank(options.namedCredential)) {
            throw new CalloutConfigException('Named Credential is required for relative endpoints.');
        }
        if (!endpoint.startsWith('/')) {
            endpoint = '/' + endpoint;
        }
        return 'callout:' + options.namedCredential + endpoint;
    }

    private static String appendQueryParams(String endpoint, Map<String, String> queryParams) {
        if (queryParams == null || queryParams.isEmpty()) {
            return endpoint;
        }
        List<String> pairs = new List<String>();
        for (String key : queryParams.keySet()) {
            String value = queryParams.get(key);
            String encodedKey = EncodingUtil.urlEncode(key, 'UTF-8');
            String encodedValue = value == null ? '' : EncodingUtil.urlEncode(value, 'UTF-8');
            pairs.add(encodedKey + '=' + encodedValue);
        }
        String joiner = endpoint.contains('?') ? '&' : '?';
        return endpoint + joiner + String.join(pairs, '&');
    }
}
