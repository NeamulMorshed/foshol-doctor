import argparse
import asyncio
from datetime import timedelta
from uuid import UUID

from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.identity.application.issue_enrolment_code import IssuedCode, IssueEnrolmentCode
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.settings import get_settings


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(
        prog="fasol-enrolment-code", description="Issue a device enrolment code (plan §6.1)."
    )
    parser.add_argument("--organization-id", type=UUID, required=True)
    parser.add_argument("--days", type=int, default=30)
    parser.add_argument("--max-uses", type=int, default=50)
    args = parser.parse_args(argv)
    issued = asyncio.run(_issue(OrganizationId(args.organization_id), args.days, args.max_uses))
    # stdout carries the code only, so scripts and CI can capture it.
    print(issued.code)


async def _issue(organization_id: OrganizationId, days: int, max_uses: int) -> IssuedCode:
    engine = create_async_engine(get_settings().database_url)
    try:
        factory = async_sessionmaker(engine, expire_on_commit=False)
        return await IssueEnrolmentCode(
            uow_factory=lambda org: SqlIdentityUnitOfWork(factory, org)
        )(organization_id, valid_for=timedelta(days=days), max_uses=max_uses)
    finally:
        await engine.dispose()
