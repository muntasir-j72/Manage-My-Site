const common = ['Project Manager', 'Stakeholder', 'Viewer'];
const projectRoles = {
  Private: ['Builder', 'Planning Engineer', 'Engineer', 'Contractor', ...common],
  Government: ['Executive Engineer', 'Deputy Engineer', 'Junior Engineer',
    'Government Contractor', 'Team Engineer', 'Subcontractor', ...common],
};

export const reviewChain = {
  Private: ['Engineer', 'Builder'],
  Government: ['Team Engineer', 'Government Contractor', 'Junior Engineer',
    'Deputy Engineer', 'Executive Engineer'],
};

export const rolesFor = type => projectRoles[type] ?? [];
export const webAllowed = (type, role) => rolesFor(type).includes(role) &&
  !['Contractor', 'Subcontractor'].includes(role);
export const readOnly = role => ['Stakeholder', 'Viewer'].includes(role);
export const canPlan = role => ['Builder', 'Planning Engineer', 'Executive Engineer', 'Team Engineer'].includes(role);
export const canRecordUsage = role => canPlan(role) || ['Engineer', 'Government Contractor'].includes(role);
export const nextReview = (type, role) => {
  const chain = reviewChain[type] ?? [];
  const index = chain.indexOf(role === 'Planning Engineer' && type === 'Private' ? 'Engineer' : role);
  return index < 0 ? null : chain[index + 1] ?? null;
};
export const canReview = (type, role, stage) => webAllowed(type, role) &&
  (role === stage || (type === 'Private' && role === 'Planning Engineer' && stage === 'Engineer'));
export const categoryFor = role => {
  if (role.includes('Engineer')) return 'Engineer';
  if (role.includes('Contractor') || role === 'Subcontractor') return 'Contractor';
  return role;
};
export function lowerAuthority(type, role) {
  const chain = type === 'Private'
    ? ['Builder', 'Engineer', 'Contractor']
    : ['Executive Engineer', 'Deputy Engineer', 'Junior Engineer', 'Government Contractor', 'Team Engineer', 'Subcontractor'];
  if (readOnly(role) || role === 'Project Manager') return chain[0];
  const index = chain.indexOf(role === 'Planning Engineer' ? 'Engineer' : role);
  return index < 0 ? null : chain[index + 1] ?? null;
}
