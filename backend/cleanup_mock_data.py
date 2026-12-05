"""
One-time production cleanup script to remove seeded mock/demo users and their
associated listings, requirements, bookings, and subscriptions.

Preserves:
- Admin account (admin@propertyhub.ng)
- SubscriptionPlan definitions
- All real registered users and their data
"""

import asyncio
from sqlalchemy import delete, or_
from sqlalchemy.future import select

from app.core.database import AsyncSessionLocal
from app.models.user import User, VerificationDocument
from app.models.listing import Listing, ListingAvailability
from app.models.requirement import Requirement, AIMatch
from app.models.booking import Booking, Inspection, Conversation, Message
from app.models.investment import InvestmentProperty, UserInvestment
from app.models.subscription import (
    UserSubscription,
    SubscriptionPayment,
    ListingBoost,
    SubscriptionAuditLog,
)
from app.models.support import SupportTicket

DEMO_EMAILS = [
    "agent@apexproperties.ng",
    "dealer@autoworx.ng",
    "seeker@gmail.com",
]

SEEDED_INVESTMENT_DEVELOPERS = [
    "Eko Atlantic Horizon Developments Ltd",
    "Highland Urban Infrastructure Consortium",
    "Apex Prime Properties & Hospitality",
]


async def cleanup_mock_data():
    async with AsyncSessionLocal() as db:
        res = await db.execute(select(User).where(User.email.in_(DEMO_EMAILS)))
        demo_users = res.scalars().all()
        demo_user_ids = [u.id for u in demo_users]

        demo_listing_ids = []
        if demo_users:
            print(f"Found {len(demo_users)} demo users to remove: {[u.email for u in demo_users]}")

            # Find listings and requirements owned by demo users
            listing_res = await db.execute(
                select(Listing.id).where(Listing.user_id.in_(demo_user_ids))
            )
            demo_listing_ids = [row[0] for row in listing_res.all()]

            req_res = await db.execute(
                select(Requirement.id).where(Requirement.user_id.in_(demo_user_ids))
            )
            demo_req_ids = [row[0] for row in req_res.all()]

            # Clean up child records referencing demo listings or requirements
            if demo_req_ids:
                await db.execute(delete(AIMatch).where(AIMatch.requirement_id.in_(demo_req_ids)))

            if demo_listing_ids:
                await db.execute(delete(AIMatch).where(AIMatch.listing_id.in_(demo_listing_ids)))
                await db.execute(delete(ListingBoost).where(ListingBoost.listing_id.in_(demo_listing_ids)))
                await db.execute(delete(ListingAvailability).where(ListingAvailability.listing_id.in_(demo_listing_ids)))
                await db.execute(delete(Inspection).where(Inspection.listing_id.in_(demo_listing_ids)))
                await db.execute(delete(Booking).where(Booking.listing_id.in_(demo_listing_ids)))

            await db.execute(delete(Booking).where(Booking.renter_id.in_(demo_user_ids)))
            await db.execute(delete(Inspection).where(Inspection.requester_id.in_(demo_user_ids)))

            conv_res = await db.execute(
                select(Conversation.id).where(
                    or_(
                        Conversation.participant_1_id.in_(demo_user_ids),
                        Conversation.participant_2_id.in_(demo_user_ids),
                    )
                )
            )
            conv_ids = [row[0] for row in conv_res.all()]
            if conv_ids:
                await db.execute(delete(Message).where(Message.conversation_id.in_(conv_ids)))
                await db.execute(delete(Conversation).where(Conversation.id.in_(conv_ids)))

            await db.execute(delete(Message).where(Message.sender_id.in_(demo_user_ids)))
            await db.execute(delete(Requirement).where(Requirement.user_id.in_(demo_user_ids)))
            await db.execute(delete(UserInvestment).where(UserInvestment.user_id.in_(demo_user_ids)))
            await db.execute(delete(ListingBoost).where(ListingBoost.user_id.in_(demo_user_ids)))
            await db.execute(delete(SubscriptionPayment).where(SubscriptionPayment.user_id.in_(demo_user_ids)))
            await db.execute(delete(SubscriptionAuditLog).where(SubscriptionAuditLog.user_id.in_(demo_user_ids)))
            await db.execute(delete(UserSubscription).where(UserSubscription.user_id.in_(demo_user_ids)))
            await db.execute(delete(SupportTicket).where(SupportTicket.user_id.in_(demo_user_ids)))
            await db.execute(delete(VerificationDocument).where(VerificationDocument.user_id.in_(demo_user_ids)))
            await db.execute(delete(Listing).where(Listing.user_id.in_(demo_user_ids)))

        # Remove seeded mock investment properties (including those seeded with developer_id=NULL)
        inv_filters = [
            InvestmentProperty.developer_name.in_(SEEDED_INVESTMENT_DEVELOPERS),
        ]
        if demo_user_ids:
            inv_filters.append(InvestmentProperty.developer_id.in_(demo_user_ids))

        inv_res = await db.execute(select(InvestmentProperty.id).where(or_(*inv_filters)))
        seeded_inv_ids = [row[0] for row in inv_res.all()]
        if seeded_inv_ids:
            await db.execute(delete(UserInvestment).where(UserInvestment.investment_id.in_(seeded_inv_ids)))
            await db.execute(delete(InvestmentProperty).where(InvestmentProperty.id.in_(seeded_inv_ids)))

        if demo_user_ids:
            await db.execute(delete(User).where(User.id.in_(demo_user_ids)))

        if not demo_users and not seeded_inv_ids:
            print("No mock users or seeded investments found in database. Nothing to clean up.")
            return

        await db.commit()
        print(
            f"Cleanup complete. Removed {len(demo_users)} demo users, "
            f"{len(demo_listing_ids)} seeded listings, and {len(seeded_inv_ids)} seeded investments. "
            "Admin and real users were preserved."
        )


if __name__ == "__main__":
    asyncio.run(cleanup_mock_data())
