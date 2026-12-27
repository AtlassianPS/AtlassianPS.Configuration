using System;
using System.Collections;
using System.Collections.Generic;
using System.Management.Automation;
using Microsoft.PowerShell.Commands;

namespace AtlassianPS
{
    public enum ServerType
    {
        BITBUCKET,
        CONFLUENCE,
        JIRA
    }

    public class MessageStyle {
        public MessageStyle()
        {
            Indent = 4;
            TimeStamp = true;
            BreadCrumbs = false;
            FunctionName = true;
        }

        public MessageStyle(UInt32 Indent, Boolean TimeStamp, Boolean BreadCrumbs, Boolean FunctionName)
        {
            this.Indent = Indent;
            this.TimeStamp = TimeStamp;
            this.BreadCrumbs = BreadCrumbs;
            this.FunctionName = FunctionName;
        }

        public UInt32 Indent { get; set; }
        public Boolean TimeStamp { get; set; }
        public Boolean BreadCrumbs { get; set; }
        public Boolean FunctionName { get; set; }
    }

    [Serializable]
    public class ServerData
    {
        public ServerData(UInt32 Id, String Name, String Url, ServerType Type)
        {
            Uri tempUri;
            Uri.TryCreate(Url, UriKind.RelativeOrAbsolute, out tempUri);

            this.Id = Id;
            this.Name = Name;
            this.Uri = tempUri;
            this.Type = Type;
        }

        public ServerData(IDictionary Table)
        {
            bool foundId = false;
            bool foundName = false;
            bool foundUri = false;
            bool foundType = false;

            foreach (object key in Table.Keys)
            {
                switch (key.ToString().ToLower())
                {
                    case "id":
                        Id = Convert.ToUInt32(Table[key]);
                        foundId = true;
                        break;
                    case "name":
                        Name = (String)Table[key];
                        foundName = true;
                        break;
                    case "uri":
                        Uri tempUri;
                        Uri.TryCreate(Table[key].ToString(), UriKind.RelativeOrAbsolute, out tempUri);
                        Uri = tempUri;
                        foundUri = true;
                        break;
                    case "type":
                        Type = (ServerType)Enum.Parse(typeof(ServerType), (Table[key].ToString()), true);
                        foundType = true;
                        break;
                    case "headers":
                        // Profiles saved by 0.2.x may hold authentication headers; dropping them keeps the profile usable.
                        headers = RequestHeaders.Copy(Table[key], true);
                        break;
                    default:
                        break;
                }
            }
            if (!(foundId && foundName && foundUri && foundType))
                throw new ArgumentException("Must contain Id, Name, Uri and Type.");
        }

        private Hashtable headers = new Hashtable(StringComparer.OrdinalIgnoreCase);

        public UInt32 Id { get; set; }
        public String Name { get; set; }
        public Uri Uri { get; set; }
        public ServerType Type { get; set; }
        // public Boolean IsCloudServer { get; set; }

        // Reading returns a copy, so every change passes the validation of the setter.
        public Hashtable Headers
        {
            get { return RequestHeaders.Copy(headers, false); }
            set { headers = RequestHeaders.Copy(value, false); }
        }

        public override String ToString()
        {
            return String.Format("{0} ({1})", Name, Uri);
        }
    }

    // Converts and validates in place of PowerShell, whose conversion errors repeat the rejected value and any secret in it.
    [AttributeUsage(AttributeTargets.Field | AttributeTargets.Property)]
    public sealed class EndpointTransformationAttribute : ArgumentTransformationAttribute
    {
        public override Object Transform(EngineIntrinsics engineIntrinsics, Object inputData)
        {
            var wrapped = inputData as PSObject;
            var value = wrapped == null ? inputData : wrapped.BaseObject;
            var uri = value as Uri;
            if (value is String)
            {
                Uri.TryCreate((String)value, UriKind.Absolute, out uri);
            }
            else if (value != null && uri == null)
            {
                // The binder offers a whole pipeline object first; leaving it unchanged lets its Uri property bind.
                return inputData;
            }

            try
            {
                ConnectionRegistry.ValidateEndpoint(uri, null);
            }
            catch (ArgumentException exception)
            {
                throw new ArgumentTransformationMetadataException(exception.Message);
            }

            return uri;
        }
    }

    // Rejects at binding time, before a command changes a profile, and without repeating a rejected value.
    [AttributeUsage(AttributeTargets.Field | AttributeTargets.Property)]
    public sealed class HeadersTransformationAttribute : ArgumentTransformationAttribute
    {
        public override Object Transform(EngineIntrinsics engineIntrinsics, Object inputData)
        {
            try
            {
                return RequestHeaders.Copy(inputData, false);
            }
            catch (ArgumentException exception)
            {
                throw new ArgumentTransformationMetadataException(exception.Message);
            }
        }
    }

    // Custom headers are saved in plain text and sent with every request to their endpoint.
    // They must not carry credentials or change how a request is framed or routed by the HTTP stack.
    // Messages name a rejected header but never repeat a value.
    internal static class RequestHeaders
    {
        private static readonly String[] managedNames = new String[]
        {
            "Connection", "Content-Length", "Content-Type", "Expect", "Host", "Keep-Alive", "Proxy-Connection", "TE", "Trailer",
            "Transfer-Encoding", "Upgrade"
        };

        // Covers Authorization, Proxy-Authorization, Cookie, Set-Cookie, X-Auth-Token, X-API-Key, Client-Secret and similar.
        private static readonly String[] credentialNameParts = new String[]
        {
            "auth", "cookie", "token", "secret", "passw", "credential", "apikey", "api-key", "subscription-key",
            "session-id", "sessionid"
        };

        private const String TokenSymbols = "!#$%&'*+-.^_`|~";

        // Returns a case-insensitive copy with string values.
        // With dropRejected, invalid entries are skipped instead of failing the whole table.
        internal static Hashtable Copy(Object input, Boolean dropRejected)
        {
            var copy = new Hashtable(StringComparer.OrdinalIgnoreCase);
            var raw = Unwrap(input);
            var table = raw as IDictionary;
            if (table == null)
            {
                // 0.2.x saved profiles without headers as an empty string.
                if (raw == null || dropRejected)
                {
                    return copy;
                }

                throw new ArgumentException("Headers must be a hashtable of header names and values.");
            }

            foreach (DictionaryEntry entry in table)
            {
                String name = Unwrap(entry.Key) as String;
                String value;
                String problem = Check(name, Unwrap(entry.Value), out value);
                if (problem == null && copy.ContainsKey(name))
                {
                    problem = String.Format("Header '{0}' is supplied more than once.", name);
                }

                if (problem == null)
                {
                    copy[name] = value;
                }
                else if (!dropRejected)
                {
                    throw new ArgumentException(problem);
                }
            }

            return copy;
        }

        private static String Check(String name, Object rawValue, out String value)
        {
            value = null;
            if (!IsToken(name))
            {
                return "A header name is empty or contains characters that HTTP does not allow in a name.";
            }

            foreach (String managed in managedNames)
            {
                if (String.Equals(name, managed, StringComparison.OrdinalIgnoreCase))
                {
                    return String.Format("Header '{0}' is managed by the HTTP client and cannot be set.", name);
                }
            }

            foreach (String part in credentialNameParts)
            {
                if (name.IndexOf(part, StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    return String.Format(
                        "Header '{0}' may carry credentials. Supply authentication when connecting instead.",
                        name);
                }
            }

            if (rawValue is String || (rawValue != null && rawValue.GetType().IsPrimitive))
            {
                value = Convert.ToString(rawValue, System.Globalization.CultureInfo.InvariantCulture);
            }

            if (value == null || !IsSingleLine(value))
            {
                value = null;
                return String.Format("The value of header '{0}' must be one line of printable ASCII text.", name);
            }

            return null;
        }

        private static Boolean IsToken(String name)
        {
            if (String.IsNullOrEmpty(name))
            {
                return false;
            }

            foreach (Char character in name)
            {
                if (character > 0x7E || !(Char.IsLetterOrDigit(character) || TokenSymbols.IndexOf(character) >= 0))
                {
                    return false;
                }
            }

            return true;
        }

        private static Boolean IsSingleLine(String value)
        {
            foreach (Char character in value)
            {
                if (character != '\t' && (character < 0x20 || character > 0x7E))
                {
                    return false;
                }
            }

            return true;
        }

        private static Object Unwrap(Object input)
        {
            var wrapped = input as PSObject;
            return wrapped == null ? input : wrapped.BaseObject;
        }
    }

    public sealed class Connection : IDisposable
    {
        private readonly ConnectionRegistry registry;
        private PSCredential credential;
        private System.Security.SecureString token;
        private WebRequestSession webSession;
        private Hashtable requestHeaders;

        internal Connection(
            ConnectionRegistry registry,
            String name,
            Uri baseUri,
            String mode,
            String email,
            PSCredential credential,
            System.Security.SecureString token,
            Hashtable requestHeaders)
        {
            this.registry = registry;
            InstanceId = Guid.NewGuid();
            Name = name;
            Product = registry.Product;
            BaseUri = baseUri;
            AuthenticationMode = mode;
            Username = credential == null ? email : credential.UserName;
            AuthenticationUsername = Username;
            this.credential = credential == null
                ? null
                : new PSCredential(credential.UserName, credential.Password.Copy());
            this.token = token;
            this.requestHeaders = requestHeaders;
            Uri = baseUri;
            State = "Candidate";
        }

        public Guid InstanceId { get; private set; }
        public String Name { get; private set; }
        public String Product { get; private set; }
        // The address the user named; BaseUri is where requests go, which can be the Cloud API gateway.
        public Uri Uri { get; private set; }
        public Uri BaseUri { get; private set; }
        public Uri SiteUri { get; private set; }
        public String CloudId { get; private set; }
        public String DeploymentType { get; private set; }
        public String Username { get; private set; }
        // What the user signs in with; validation can replace Username with an account ID.
        public String AuthenticationUsername { get; private set; }
        public String AuthenticationMode { get; private set; }
        public String State { get; private set; }

        public Boolean IsDefault
        {
            get { return State == "Active" && Object.ReferenceEquals(registry.Default, this); }
        }

        internal ConnectionRegistry Registry
        {
            get { return registry; }
        }

        public void SetEndpoint(Uri baseUri, Uri siteUri, String cloudId)
        {
            AssertCandidate();

            // A validation result describes one endpoint, so it must not carry over to another.
            if (DeploymentType != null)
            {
                throw new InvalidOperationException("Set the endpoint before the validation result.");
            }

            var validBaseUri = ConnectionRegistry.ValidateEndpoint(baseUri, "baseUri");
            var validSiteUri = siteUri == null ? null : ConnectionRegistry.ValidateEndpoint(siteUri, "siteUri");
            BaseUri = validBaseUri;
            SiteUri = validSiteUri;
            CloudId = String.IsNullOrEmpty(cloudId) ? null : cloudId;
        }

        public void SetValidationResult(String deploymentType, String username)
        {
            AssertCandidate();

            // One spelling for every product, so listings of different products read alike.
            if (deploymentType != "Cloud" && deploymentType != "Server" && deploymentType != "Data Center")
            {
                throw new ArgumentException("Deployment type must be Cloud, Server or Data Center.", "deploymentType");
            }

            DeploymentType = deploymentType;
            if (!String.IsNullOrEmpty(username))
            {
                Username = username;
            }
        }

        // Compare the URI the user named: a discovered endpoint is known only after validation.
        internal Boolean IsMadeFor(Uri endpoint)
        {
            return Uri == endpoint;
        }

        internal Boolean IsSameSignIn(Connection other)
        {
            return IsMadeFor(other.Uri) &&
                String.Equals(Username, other.Username, StringComparison.OrdinalIgnoreCase) &&
                (Username != null || AuthenticationMode == other.AuthenticationMode);
        }

        internal void Activate()
        {
            AssertCandidate();
            State = "Active";
        }

        public String GetAuthorizationHeader()
        {
            if (State == "Disconnected")
            {
                throw new InvalidOperationException("Connection is disconnected.");
            }

            if (AuthenticationMode == "Anonymous")
            {
                return null;
            }

            String secret = null;
            IntPtr pointer = IntPtr.Zero;
            try
            {
                var secure = credential == null ? token : credential.Password;
                pointer = System.Runtime.InteropServices.Marshal.SecureStringToBSTR(secure);
                secret = System.Runtime.InteropServices.Marshal.PtrToStringBSTR(pointer);
                if (AuthenticationMode == "PersonalAccessToken")
                {
                    return "Bearer " + secret;
                }

                return "Basic " + Convert.ToBase64String(
                    System.Text.Encoding.UTF8.GetBytes(AuthenticationUsername + ":" + secret));
            }
            finally
            {
                if (pointer != IntPtr.Zero)
                {
                    System.Runtime.InteropServices.Marshal.ZeroFreeBSTR(pointer);
                }

                secret = null;
            }
        }

        // Returns a copy that the caller disposes, or null for an anonymous connection.
        public System.Security.SecureString GetSecret()
        {
            if (State == "Disconnected")
            {
                throw new InvalidOperationException("Connection is disconnected.");
            }

            if (AuthenticationMode == "Anonymous")
            {
                return null;
            }

            return credential == null ? token.Copy() : credential.Password.Copy();
        }

        // Custom headers belong to the endpoint the user named.
        // A discovered endpoint on another authority, such as the Cloud API gateway, must not receive them.
        public Hashtable GetRequestHeaders(Uri destination)
        {
            if (State == "Disconnected")
            {
                throw new InvalidOperationException("Connection is disconnected.");
            }

            if (destination == null || !destination.IsAbsoluteUri)
            {
                throw new ArgumentException("Destination must be an absolute URI.", "destination");
            }

            if (Uri.Compare(destination, Uri, UriComponents.SchemeAndServer, UriFormat.UriEscaped,
                    StringComparison.OrdinalIgnoreCase) != 0)
            {
                return new Hashtable(StringComparer.OrdinalIgnoreCase);
            }

            return new Hashtable(requestHeaders, StringComparer.OrdinalIgnoreCase);
        }

        public WebRequestSession GetWebSession()
        {
            if (State == "Disconnected")
            {
                throw new InvalidOperationException("Connection is disconnected.");
            }

            if (webSession == null)
            {
                webSession = new WebRequestSession();
            }

            return webSession;
        }

        public void Dispose()
        {
            if (State == "Active")
            {
                registry.Forget(this);
            }

            if (credential != null)
            {
                credential.Password.Dispose();
            }

            if (token != null)
            {
                token.Dispose();
            }

            credential = null;
            token = null;
            requestHeaders.Clear();

            if (webSession != null)
            {
                webSession.Headers.Clear();
                webSession.Cookies = new System.Net.CookieContainer();
            }

            var disposableSession = (webSession as object) as IDisposable;
            if (disposableSession != null)
            {
                disposableSession.Dispose();
            }

            webSession = null;
            State = "Disconnected";
        }

        public override String ToString()
        {
            return Product + ":" + Name + " (" + Uri + ")";
        }

        private void AssertCandidate()
        {
            if (State != "Candidate")
            {
                throw new InvalidOperationException("Only an unregistered candidate can change its endpoint or validation result.");
            }
        }
    }

    // Holds the live connections of one product.
    // AtlassianPS.Configuration keeps one instance per product in its module scope, so each runspace and each import has its own.
    public sealed class ConnectionRegistry : IDisposable
    {
        private readonly List<Connection> connections = new List<Connection>();
        private Connection defaultConnection;

        public ConnectionRegistry(String product)
        {
            if (String.IsNullOrWhiteSpace(product))
            {
                throw new ArgumentException("Product cannot be empty.", "product");
            }

            Product = product;
        }

        public String Product { get; private set; }
        public Boolean IsDisposed { get; private set; }

        public Connection Default
        {
            get { return defaultConnection; }
        }

        public Connection NewCandidate(
            String name,
            Uri uri,
            String authenticationMode,
            String emailAddress,
            PSCredential credential,
            Object token)
        {
            return NewCandidate(name, uri, authenticationMode, emailAddress, credential, token, null);
        }

        // Headers are the custom, non-secret headers of a saved profile, sent only to the endpoint given here.
        public Connection NewCandidate(
            String name,
            Uri uri,
            String authenticationMode,
            String emailAddress,
            PSCredential credential,
            Object token,
            Hashtable headers)
        {
            AssertNotDisposed();
            Uri baseUri = ValidateEndpoint(uri, "uri");
            Hashtable requestHeaders = RequestHeaders.Copy(headers, false);
            Connection existing = Find(name);
            if (existing != null && !existing.IsMadeFor(baseUri))
            {
                throw NameInUse(existing);
            }

            // PowerShell passes $null to a String parameter as an empty string.
            if (String.IsNullOrEmpty(emailAddress))
            {
                emailAddress = null;
            }

            switch (authenticationMode)
            {
                case "Credential":
                    if (credential == null || credential == PSCredential.Empty ||
                        String.IsNullOrWhiteSpace(credential.UserName) || credential.Password.Length == 0)
                    {
                        throw new ArgumentException("Credential must contain a username and password.", "credential");
                    }

                    AssertUnused(emailAddress != null || token != null);
                    break;
                case "ApiToken":
                    if (String.IsNullOrWhiteSpace(emailAddress))
                    {
                        throw new ArgumentException("ApiToken requires EmailAddress.", "emailAddress");
                    }

                    AssertUnused(credential != null);
                    break;
                case "PersonalAccessToken":
                    AssertUnused(emailAddress != null || credential != null);
                    break;
                case "Anonymous":
                    AssertUnused(emailAddress != null || credential != null || token != null);
                    break;
                default:
                    throw new ArgumentException(
                        "Authentication mode must be Credential, ApiToken, PersonalAccessToken or Anonymous.",
                        "authenticationMode");
            }

            System.Security.SecureString ownedToken = null;
            if (authenticationMode == "ApiToken" || authenticationMode == "PersonalAccessToken")
            {
                ownedToken = CopyToken(token);
            }

            return new Connection(this, name, baseUri, authenticationMode, emailAddress, credential, ownedToken, requestHeaders);
        }

        public Connection Register(Connection candidate, Boolean makeDefault)
        {
            AssertNotDisposed();
            AssertOwned(candidate);
            if (candidate.State != "Candidate")
            {
                throw new InvalidOperationException("Only an unregistered candidate can be registered.");
            }

            if (String.IsNullOrEmpty(candidate.DeploymentType))
            {
                throw new InvalidOperationException("Validate the product endpoint and identity before registration.");
            }

            // The same user signing in to the same endpoint again renews the connection, for example with a rotated token.
            Connection existing = Find(candidate.Name);
            if (existing != null)
            {
                if (!existing.IsSameSignIn(candidate))
                {
                    throw NameInUse(existing);
                }

                makeDefault = makeDefault || existing.IsDefault;
                existing.Dispose();
            }

            candidate.Activate();
            connections.Add(candidate);
            if (makeDefault || defaultConnection == null)
            {
                defaultConnection = candidate;
            }

            return candidate;
        }

        public Connection Find(String name)
        {
            if (String.IsNullOrWhiteSpace(name))
            {
                throw new ArgumentException("Name cannot be empty.", "name");
            }

            foreach (Connection connection in connections)
            {
                if (String.Equals(connection.Name, name, StringComparison.OrdinalIgnoreCase))
                {
                    return connection;
                }
            }

            return null;
        }

        public Connection[] List()
        {
            return connections.ToArray();
        }

        // A null connection means the caller supplied none: use the default.
        public Connection Resolve(Connection connection)
        {
            AssertNotDisposed();
            if (connection == null)
            {
                if (defaultConnection == null)
                {
                    throw new InvalidOperationException(String.Format(
                        "No {0} connection is selected. Connect, or select a connection first.", Product));
                }

                return defaultConnection;
            }

            AssertActive(connection);
            return connection;
        }

        public void Select(Connection connection)
        {
            AssertActive(connection);
            defaultConnection = connection;
        }

        public void Disconnect(Connection connection)
        {
            AssertActive(connection);
            connection.Dispose();
        }

        public void Dispose()
        {
            foreach (Connection connection in connections.ToArray())
            {
                connection.Dispose();
            }

            IsDisposed = true;
        }

        internal void Forget(Connection connection)
        {
            connections.Remove(connection);
            if (Object.ReferenceEquals(defaultConnection, connection))
            {
                defaultConnection = null;
            }
        }

        internal static Uri ValidateEndpoint(Uri uri, String parameterName)
        {
            if (uri == null || !uri.IsAbsoluteUri || (uri.Scheme != "http" && uri.Scheme != "https") ||
                !String.IsNullOrEmpty(uri.UserInfo) || !String.IsNullOrEmpty(uri.Query) || !String.IsNullOrEmpty(uri.Fragment))
            {
                throw new ArgumentException(
                    "The endpoint must be an absolute HTTP(S) URI without user information, query or fragment.",
                    parameterName);
            }

            return new Uri(uri.AbsoluteUri.TrimEnd('/'));
        }

        private static System.Security.SecureString CopyToken(Object token)
        {
            var secure = token as System.Security.SecureString;
            if (secure != null && secure.Length > 0)
            {
                return secure.Copy();
            }

            var text = token as String;
            if (secure == null && !String.IsNullOrWhiteSpace(text))
            {
                var copy = new System.Security.SecureString();
                foreach (Char character in text)
                {
                    copy.AppendChar(character);
                }

                copy.MakeReadOnly();
                return copy;
            }

            throw new ArgumentException("Token must be a nonempty string or SecureString.", "token");
        }

        private static void AssertUnused(Boolean otherInputSupplied)
        {
            if (otherInputSupplied)
            {
                throw new ArgumentException("Supply exactly one authentication method.");
            }
        }

        private InvalidOperationException NameInUse(Connection existing)
        {
            return new InvalidOperationException(String.Format(
                "A {0} connection named '{1}' already exists for another endpoint or user. Choose another name, or disconnect '{1}' first.",
                Product,
                existing.Name));
        }

        private void AssertOwned(Connection connection)
        {
            if (connection == null)
            {
                throw new ArgumentNullException("connection");
            }

            if (!String.Equals(connection.Product, Product, StringComparison.OrdinalIgnoreCase))
            {
                throw new ArgumentException(String.Format(
                    "This is a {0} connection; expected a {1} connection.", connection.Product, Product), "connection");
            }

            if (!Object.ReferenceEquals(connection.Registry, this))
            {
                throw new InvalidOperationException(
                    "This connection belongs to another PowerShell runspace or an earlier import of AtlassianPS.Configuration. Connect again in this runspace.");
            }
        }

        private void AssertActive(Connection connection)
        {
            AssertNotDisposed();
            AssertOwned(connection);
            if (connection.State == "Disconnected")
            {
                throw new InvalidOperationException(String.Format(
                    "The {0} connection '{1}' is disconnected. Connect again.", Product, connection.Name));
            }

            if (connection.State != "Active")
            {
                throw new InvalidOperationException("The connection is not registered.");
            }
        }

        private void AssertNotDisposed()
        {
            if (IsDisposed)
            {
                throw new InvalidOperationException(
                    "AtlassianPS.Configuration was removed or reimported. Connect again in this runspace.");
            }
        }
    }
}
