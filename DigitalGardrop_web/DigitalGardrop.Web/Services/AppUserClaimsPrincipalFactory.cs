using System.Security.Claims;
using DigitalGardrop.Web.Models;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.Options;

namespace DigitalGardrop.Web.Services
{
    public class AppUserClaimsPrincipalFactory
        : UserClaimsPrincipalFactory<AppUser, IdentityRole<int>>
    {
        public AppUserClaimsPrincipalFactory(
            UserManager<AppUser> userManager,
            RoleManager<IdentityRole<int>> roleManager,
            IOptions<IdentityOptions> options)
            : base(userManager, roleManager, options)
        {
        }

        protected override async Task<ClaimsIdentity>
            GenerateClaimsAsync(AppUser user)
        {
            var identity = await base.GenerateClaimsAsync(user);

            var nameClaim =
                identity.FindFirst(identity.NameClaimType);

            if (nameClaim != null)
                identity.RemoveClaim(nameClaim);

            identity.AddClaim(new Claim(
                identity.NameClaimType,
                user.DisplayName
            ));

            return identity;
        }
    }
}