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
from app.models.requirement import Requirement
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


async def cleanup_mock_data():
    async with AsyncSessionLocal() as db:
        res = await db.execute(select(User).where(User.email.in_(DEMO_EMAILS)))
        demo_users = res.scalars().all()

        if not demo_users:
            print("No demo users found in database. Nothing to clean up.")
            return

        demo_user_ids = [u.id for u in demo_users]
        print(f"Found {len(demo_users)} demo users to remove: {[u.email for u in demo_users]}")

        # Find listings owned by demo users
        listing_res = await db.execute(
            select(Listing.id).where(Listing.user_id.in_(demo_user_ids))
        )
        demo_listing_ids = [row[0] for row in listing_res.all()]

        # Clean up child records referencing demo users or their listings
        if demo_listing_ids:
            await db.execute(delete(ListingBoost).where(ListingBoost.listing_id.in_(demo_listing_ids)))
            await db.execute(delete(ListingAvailability).where(ListingAvailability.listing_id.in_(demo_listing_ids)))
            await db.execute(delete(Inspection).where(Inspection.listing_id.in_(demo_listing_ids)))
            await db.execute(delete(Booking).where(Booking.listing_id.in_(demo_listing_ids)))

        await db.execute(delete(Booking).where(Booking.renter_id.in_(demo_user_ids)))
        await db.execute(
            delete(Inspection).where(
                or_(Inspection.user_id.in_(demo_user_ids), Inspection.agent_id.in_(demo_user_ids))
            )
        )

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
        await db.execute(delete(InvestmentProperty).where(InvestmentProperty.developer_id.in_(demo_user_ids)))
        await db.execute(delete(ListingBoost).where(ListingBoost.user_id.in_(demo_user_ids)))
        await db.execute(delete(SubscriptionPayment).where(SubscriptionPayment.user_id.in_(demo_user_ids)))
        await db.execute(delete(SubscriptionAuditLog).where(SubscriptionAuditLog.user_id.in_(demo_user_ids)))
        await db.execute(delete(UserSubscription).where(UserSubscription.user_id.in_(demo_user_ids)))
        await db.execute(delete(SupportTicket).where(SupportTicket.user_id.in_(demo_user_ids)))
        await db.execute(delete(VerificationDocument).where(VerificationDocument.user_id.in_(demo_user_ids)))
        await db.execute(delete(Listing).where(Listing.user_id.in_(demo_user_ids)))
        await db.execute(delete(User).where(User.id.in_(demo_user_ids)))

        await db.commit()
        print(
            f"Cleanup complete. Removed {len(demo_users)} demo users and {len(demo_listing_ids)} seeded listings. "
            "Admin and real users were preserved."
        )


if __name__ == "__main__":
    asyncio.run(cleanup_mock_data())
