using System.Security.Cryptography;
using System.Text;

namespace KempuNela;

static class Secrets
{
    // Characters that cannot be mistaken for each other, and no vowels, so a
    // code never spells a word.
    public static string NewCode() => RandomNumberGenerator.GetString("BCDFGHJKMNPQRTVWXYZ2346789", 6);
    public static string NewToken() => RandomNumberGenerator.GetHexString(40, lowercase: true);
    public static string Fingerprint(string token) => Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(token)));

    /// <summary>Every shell is a fair fall. No mouths showing counts double.</summary>
    public static int ThrowShells(int shells)
    {
        var up = 0;
        for (var i = 0; i < shells; i++) up += RandomNumberGenerator.GetInt32(2);
        return up == 0 ? shells * 2 : up;
    }
}
