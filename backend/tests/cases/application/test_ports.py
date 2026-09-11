from fasol_api.cases.application.ports import CaseEventRepository, UnitOfWork
from fasol_api.cases.infrastructure.sql_case_event_repository import SqlCaseEventRepository


def test_the_in_memory_fakes_satisfy_the_ports(uow):
    assert isinstance(uow, UnitOfWork)
    assert isinstance(uow.case_events, CaseEventRepository)


def test_the_sql_repository_satisfies_its_port():
    assert isinstance(SqlCaseEventRepository(session=None), CaseEventRepository)
