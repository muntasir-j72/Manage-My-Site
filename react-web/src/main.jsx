import React, { useState } from 'react';
import { createRoot } from 'react-dom/client';
import {
  rolesFor, webAllowed, readOnly, canPlan, canRecordUsage, nextReview, canReview,
  categoryFor, lowerAuthority, reviewChain,
} from './policy.js';
import './style.css';

const categories = ['Engineer', 'Contractor', 'Project Manager', 'Builder', 'Stakeholder', 'Viewer'];
const demoProjects = [
  { id: 'private', type: 'Private', name: 'Northside Community Centre', place: 'Bristol' },
  { id: 'public', type: 'Government', name: 'Riverside Flood Defence', place: 'Somerset' },
];
const demoMemberships = {};
const accounts = [];
for (const project of demoProjects) {
  for (const role of rolesFor(project.type)) {
    const id = role.toLowerCase().replaceAll(' ', '-');
    const email = id + '@demo.local';
    if (!accounts.some(account => account.email === email)) {
      accounts.push({ email, name: role, category: categoryFor(role) });
    }
    demoMemberships[project.id + ':' + email] = role;
  }
}
const starterTasks = () => [
  { id: 'foundation', name: 'Foundation', code: '1.1', baseline: '2026-06-12', current: '2026-06-12' },
  { id: 'structure', name: 'Structure', code: '1.2', baseline: '2026-06-22', current: '2026-06-24', predecessor: 'foundation' },
];
const seedPlan = () => ({ tasks: [], reports: [], resources: [], queries: [], events: [], milestones: [] });
const seed = Object.fromEntries(demoProjects.map(project => [project.id, {
  ...seedPlan(),
  tasks: starterTasks(),
  reports: [
    { id: 'foundation-report', name: 'Foundation completion', stage: 'Published', task: 'foundation' },
    { id: 'structure-report', name: 'Structure progress evidence', stage: reviewChain[project.type][0], task: 'structure' },
  ],
}]));
const newId = () => globalThis.crypto.randomUUID();

function Form({ onSubmit, children, label }) {
  return <form className="module-form" onSubmit={event => {
    event.preventDefault();
    const data = Object.fromEntries(new FormData(event.currentTarget));
    onSubmit(data);
    event.currentTarget.reset();
  }}>{children}<button className="primary">{label}</button></form>;
}
function Field({ label, name, type = 'text', ...props }) {
  return <label>{label}<input name={name} type={type} required {...props} /></label>;
}

function Schedule({ tasks }) {
  if (!tasks.length) return null;
  const dates = tasks.flatMap(task => [Date.parse(task.baseline), Date.parse(task.current)]);
  const start = Math.min(...dates);
  const end = Math.max(...dates);
  const position = date => end === start ? 50 : 4 + 92 * (Date.parse(date) - start) / (end - start);
  return <figure className="schedule">
    <figcaption>Baseline and current schedule</figcaption>
    <div className="schedule-dates"><span>{new Date(start).toISOString().slice(0, 10)}</span><span>{new Date(end).toISOString().slice(0, 10)}</span></div>
    {tasks.map(task => <div className="schedule-row" key={task.id}>
      <span>{task.code} · {task.name}</span>
      <div className="schedule-track" role="img" aria-label={`Baseline ${task.baseline}, current ${task.current}`}>
        <i className="schedule-baseline" style={{ left: position(task.baseline) + '%' }} />
        <i className="schedule-current" style={{ left: position(task.current) + '%' }} />
      </div>
    </div>)}
    <small>Grey marker = baseline · Blue marker = current</small>
  </figure>;
}

export function App() {
  const [projects, setProjects] = useState(demoProjects);
  const [users, setUsers] = useState(accounts);
  const [account, setAccount] = useState('engineer@demo.local');
  const [memberships, setMemberships] = useState(demoMemberships);
  const [invitations, setInvitations] = useState({});
  const [projectId, setProjectId] = useState('private');
  const [view, setView] = useState('Overview');
  const [data, setData] = useState(seed);
  const [notice, setNotice] = useState('');
  const user = users.find(item => item.email === account);
  const memberRole = id => memberships[id + ':' + account];
  const available = projects.filter(item => webAllowed(item.type, memberRole(item.id)));
  const project = available.find(item => item.id === projectId) ?? available[0];
  const role = project && memberRole(project.id);
  const state = project && data[project.id];
  const privateAccess = role && !readOnly(role);
  const ownsProject = project && role === (project.type === 'Private' ? 'Builder' : 'Executive Engineer');
  const nav = ['Overview', 'Planning', 'Reviews', ...(privateAccess ? ['Resources', 'Activity'] : []), 'Queries'];
  const page = nav.includes(view) ? view : 'Overview';
  const completed = new Set(state?.reports.filter(report => report.stage === 'Published').map(report => report.task));
  const progress = state?.tasks.length ? Math.round(100 * state.tasks.filter(task => completed.has(task.id)).length / state.tasks.length) : null;
  function update(part, transform, message) {
    setData(current => {
      const previous = current[project.id];
      return { ...current, [project.id]: { ...previous, [part]: transform(previous[part]),
        ...(part === 'events' ? {} : { events: [message, ...previous.events] }) } };
    });
    setNotice(message);
  }
  function createProject({ name, place }) {
    const type = user.category === 'Builder' ? 'Private' : 'Government';
    const id = newId();
    setProjects([...projects, { id, type, name, place }]);
    setMemberships({ ...memberships, [id + ':' + account]: type === 'Private' ? 'Builder' : 'Executive Engineer' });
    setData({ ...data, [id]: seedPlan() });
    setProjectId(id);
    setView('Overview');
  }
  return <div className="shell">
    <aside>
      <div className="brand"><span className="mark">M</span> ManageMySite</div>
      <label className="label">Demo account
        <select value={account} onChange={event => { setAccount(event.target.value); setView('Overview'); setNotice(''); }}>
          {users.map(item => <option key={item.email} value={item.email}>{item.name} • {item.email}</option>)}
        </select>
      </label>
      {project && <label className="label">Project
        <select value={project.id} onChange={event => { setProjectId(event.target.value); setView('Overview'); setNotice(''); }}>
          {available.map(item => <option key={item.id} value={item.id}>{item.name}</option>)}
        </select>
      </label>}
      {project && nav.map(item => <button key={item} className={'nav ' + (page === item ? 'active' : '')}
        onClick={() => { setView(item); setNotice(''); }}>{item}</button>)}
    </aside>
    <main>
      <header><div><div className="crumb">{project?.name ?? 'Project access'}</div><h1>{project ? page : 'Workspace'}</h1></div>
        {role && <span className="pill">{project.type} · {role}</span>}
      </header>
      {notice && <p role="status" className="notice">{notice}</p>}
      {!project && <section className="card"><h2>No web projects available</h2><p>Private contractors and government subcontractors use the mobile app. Other users need an accepted project invitation.</p></section>}
      {project && page === 'Overview' && <>
        <section className="welcome"><div><h2>{project.name}</h2><p>{project.place}</p></div></section>
        <div className="stats">
          <article><small>Published progress</small><strong>{progress === null ? 'Unavailable' : progress + '%'}</strong></article>
          <article><small>Published reports</small><strong>{state.reports.filter(report => report.stage === 'Published').length}</strong></article>
          {privateAccess && <article><small>Awaiting your review</small><strong>{state.reports.filter(report => canReview(project.type, role, report.stage)).length}</strong></article>}
        </div>
        {ownsProject && <section className="card"><h2>Invite a registered account</h2>
          <Form label="Send invitation" onSubmit={({ email, assignedRole }) => {
            const address = email.trim().toLowerCase();
            const recipient = users.find(item => item.email === address);
            const key = project.id + ':' + address;
            if (!recipient || categoryFor(assignedRole) !== recipient.category || memberships[key]) {
              setNotice('Choose a compatible registered account without project membership.');
              return;
            }
            setInvitations({ ...invitations, [key]: assignedRole });
            setNotice('Invitation sent.');
          }}>
            <Field label="Registered email" name="email" type="email" />
            <label>Project role<select name="assignedRole">{rolesFor(project.type).filter(item => item !== role).map(item => <option key={item}>{item}</option>)}</select></label>
          </Form>
        </section>}
      </>}
      {project && page === 'Planning' && <section className="card">
        <h2>Work breakdown and schedule</h2>
        <Schedule tasks={state.tasks.filter(task => privateAccess || completed.has(task.id))} />
        {state.tasks.filter(task => privateAccess || completed.has(task.id)).map(task => <div className="task" key={task.id}>
          <b>{task.code} · {task.name}</b><span>Baseline {task.baseline}</span><span>Current {task.current}</span>
          {privateAccess && state.tasks.some(item => item.id === task.predecessor && item.current > task.current) &&
            <small>Current date precedes its dependency.</small>}
          {canPlan(role) && <label>Change current date<input aria-label={'Reschedule ' + task.name} type="date" value={task.current}
            onChange={event => { const current = event.target.value; if (current) update('tasks', list => list.map(item => item.id === task.id ? { ...item, current } : item), 'Schedule updated.'); }} /></label>}
        </div>)}
        {canPlan(role) && <Form label="Add task" onSubmit={entry => {
          if (state.tasks.some(task => task.code === entry.code.trim())) { setNotice('That WBS code already exists.'); return; }
          update('tasks', list => [...list, { ...entry, id: newId(), current: entry.baseline }], 'Task added.');
        }}>
          <Field label="WBS code" name="code" /><Field label="Task name" name="name" /><Field label="Baseline date" name="baseline" type="date" />
          <label>Predecessor<select name="predecessor"><option value="">None</option>{state.tasks.map(task => <option key={task.id} value={task.id}>{task.name}</option>)}</select></label>
        </Form>}
        <h2>Milestones</h2>
        {state.milestones.map(item => <p key={item.id}>{item.name} · {item.date}</p>)}
        {canPlan(role) && <Form label="Add milestone" onSubmit={entry => update('milestones', list => [...list, { ...entry, id: newId() }], 'Milestone added.')}>
          <Field label="Milestone name" name="name" /><Field label="Target date" name="date" type="date" />
        </Form>}
      </section>}
      {project && page === 'Reviews' && <section className="card"><h2>{privateAccess ? 'Evidence and review' : 'Published reports'}</h2>
        {state.reports.filter(report => privateAccess || report.stage === 'Published').map(report => <article className="review" key={report.id}>
          <div><b>{report.name}</b><small>{report.stage}{report.reason && ' · ' + report.reason}</small></div>
          {canReview(project.type, role, report.stage) && <>
            <button onClick={() => update('reports', list => list.map(item => item.id === report.id
              ? { ...item, stage: nextReview(project.type, role) ?? 'Ready to publish', reason: '' } : item), 'Approval recorded.')}>Approve</button>
            <Form label="Return for correction" onSubmit={({ reason }) => {
              if (!reason.trim()) return;
              update('reports', list => list.map(item => item.id === report.id
                ? { ...item, stage: 'Returned for correction', reason } : item), 'Evidence returned.');
            }}><Field label="Reason" name="reason" /></Form>
          </>}
          {ownsProject && report.stage === 'Ready to publish' && <button onClick={() => update('reports',
            list => list.map(item => item.id === report.id ? { ...item, stage: 'Published' } : item),
            'Report published and progress updated.')}>Publish</button>}
        </article>)}
      </section>}
      {project && page === 'Resources' && <section className="card"><h2>Usage and estimates</h2>
        {state.resources.map(item => <div className="task" key={item.id}><b>{item.name}</b>
          <span>Estimated {item.estimate} · Actual {item.actual}</span><span>Variance {(Number(item.actual) - Number(item.estimate)).toFixed(2)}</span></div>)}
        {canRecordUsage(role) && <Form label="Save usage" onSubmit={entry => update('resources', list => [
          ...list.filter(item => item.name !== entry.name), { ...entry, id: newId() },
        ], 'Resource usage saved.')}>
          <Field label="Resource" name="name" /><Field label="Estimated cost" name="estimate" type="number" min="0" step="0.01" />
          <Field label="Actual cost" name="actual" type="number" min="0" step="0.01" />
        </Form>}
      </section>}
      {project && page === 'Queries' && <section className="card"><h2>Work clarification</h2>
        {state.queries.filter(item => item.author === account || item.recipient === role || item.history.includes(role)).map(item => <article className="card" key={item.id}>
          <b>{item.message}</b><p>{item.history.join(' → ')} → {item.recipient}</p>
          {item.response && <p>Response: {item.response}</p>}
          {item.recipient === role && !item.response && <>
            <Form label="Respond" onSubmit={({ response }) => update('queries', list => list.map(query => query.id === item.id
              ? { ...query, response } : query), 'Response recorded.')}><Field label="Response" name="response" /></Form>
            {lowerAuthority(project.type, role) && <button onClick={() => update('queries', list => list.map(query => query.id === item.id
              ? { ...query, recipient: lowerAuthority(project.type, role), history: [...query.history, role] } : query), 'Query forwarded.')}>Forward</button>}
          </>}
        </article>)}
        {lowerAuthority(project.type, role) && <Form label="Send query" onSubmit={({ message }) => {
          if (message.trim()) update('queries', list => [...list, { id: newId(), message, author: account,
            recipient: lowerAuthority(project.type, role), history: [role] }], 'Query sent.');
        }}><Field label="Clarification" name="message" /></Form>}
      </section>}
      {project && page === 'Activity' && <section className="card"><h2>Project activity</h2>
        {role === 'Project Manager' && <button onClick={() => update('events', list => ['Progress reminder recorded', ...list], 'Reminder recorded locally.')}>Record reminder</button>}
        {state.events.map((event, index) => <p key={index}>{event}</p>)}
      </section>}
      {(!project || page === 'Overview') && <section className="card"><h2>Demo account and projects</h2>
        {projects.filter(item => invitations[item.id + ':' + account]).map(item => {
          const key = item.id + ':' + account;
          return <div className="task" key={key}><b>{item.name} · {invitations[key]}</b>
            <button onClick={() => {
              setMemberships({ ...memberships, [key]: invitations[key] });
              const remaining = { ...invitations };
              delete remaining[key];
              setInvitations(remaining);
              setProjectId(item.id);
            }}>Accept invitation</button></div>;
        })}
        {['Engineer', 'Builder'].includes(user.category) && <Form label={'Create ' + (user.category === 'Builder' ? 'private' : 'government') + ' project'} onSubmit={createProject}>
          <Field label="Project name" name="name" /><Field label="Location" name="place" />
        </Form>}
        <Form label="Register demo account" onSubmit={({ name, email, category }) => {
          const address = email.trim().toLowerCase();
          if (users.some(item => item.email === address)) { setNotice('That account already exists.'); return; }
          setUsers([...users, { email: address, name, category }]); setAccount(address); setNotice('Demo account registered.');
        }}>
          <Field label="Name" name="name" /><Field label="Email" name="email" type="email" />
          <label>Registration category<select name="category">{categories.map(item => <option key={item}>{item}</option>)}</select></label>
        </Form>
      </section>}
    </main>
  </div>;
}

const root = document.getElementById('root');
if (root) createRoot(root).render(<App />);
