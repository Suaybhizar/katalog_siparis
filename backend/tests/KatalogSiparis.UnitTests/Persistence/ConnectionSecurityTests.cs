using KatalogSiparis.Infrastructure.Persistence;

namespace KatalogSiparis.UnitTests.Persistence;

public sealed class ConnectionSecurityTests
{
    [Theory]
    [InlineData(@"Server=.\SQLEXPRESS;Database=K;Trusted_Connection=True;TrustServerCertificate=True")]
    [InlineData(@"Server=(localdb)\MSSQLLocalDB;Database=K;TrustServerCertificate=True")]
    [InlineData("Server=tcp:localhost,1433;Database=K;TrustServerCertificate=True")]
    [InlineData("Server=db.ornek.test;Database=K")]
    [InlineData("Server=db.ornek.test;Database=K;Encrypt=Strict")]
    public void Safe_connection_passes(string value) => ConnectionSecurity.Problem(value).Should().BeNull();

    [Theory]
    [InlineData("Server=localhost;Database=K;Encrypt=False", ConnectionSecurity.EncryptMessage)]
    [InlineData("Server=db.ornek.test;Database=K;Encrypt=Optional", ConnectionSecurity.EncryptMessage)]
    [InlineData("Server=db.ornek.test;Database=K;TrustServerCertificate=True", ConnectionSecurity.CertificateMessage)]
    [InlineData("Server=tcp:10.0.0.5,1433;Database=K;TrustServerCertificate=True", ConnectionSecurity.CertificateMessage)]
    [InlineData(@"Server=localhost.kotu.test\X;Database=K;TrustServerCertificate=True", ConnectionSecurity.CertificateMessage)]
    public void Unsafe_connection_is_reported(string value, string message) => ConnectionSecurity.Problem(value).Should().Be(message);
}
