// @vitest-environment jsdom
import React from 'react';
import { afterEach, expect, test } from 'vitest';
import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { App } from './main.jsx';

afterEach(cleanup);
const switchAccount = email => fireEvent.change(screen.getByLabelText('Demo account'), { target: { value: email } });
const open = name => fireEvent.click(screen.getByRole('button', { name, exact: true }));

test('mobile-only members cannot open either web workspace', () => {
  render(<App />);
  for (const email of ['contractor@demo.local', 'subcontractor@demo.local']) {
    switchAccount(email);
    expect(screen.getByText('No web projects available')).toBeTruthy();
    expect(screen.queryByRole('button', { name: 'Reviews' })).toBeNull();
  }
});

test('private approval advances by assigned role and only publication changes progress', () => {
  render(<App />);
  expect(screen.getByText('50%')).toBeTruthy();
  open('Reviews');
  open('Approve');
  expect(screen.getByText('Builder', { selector: 'small' })).toBeTruthy();
  expect(screen.queryByRole('button', { name: 'Approve' })).toBeNull();
  switchAccount('builder@demo.local');
  open('Reviews');
  open('Approve');
  open('Publish');
  open('Overview');
  expect(screen.getByText('100%')).toBeTruthy();
  switchAccount('viewer@demo.local');
  open('Reviews');
  expect(screen.getByText('Published reports')).toBeTruthy();
  expect(screen.queryByRole('button', { name: 'Approve' })).toBeNull();
});

test('a compatible invitation grants project access only after acceptance', () => {
  render(<App />);
  switchAccount('builder@demo.local');
  fireEvent.change(screen.getByLabelText('Name'), { target: { value: 'Ram' } });
  fireEvent.change(screen.getByLabelText('Email', { exact: true }), { target: { value: 'ram@demo.local' } });
  open('Register demo account');
  expect(screen.getByText('No web projects available')).toBeTruthy();
  switchAccount('builder@demo.local');
  fireEvent.change(screen.getByLabelText('Registered email'), { target: { value: 'ram@demo.local' } });
  fireEvent.change(screen.getByLabelText('Project role'), { target: { value: 'Planning Engineer' } });
  open('Send invitation');
  switchAccount('ram@demo.local');
  expect(screen.getByText('No web projects available')).toBeTruthy();
  open('Accept invitation');
  expect(screen.getByText('Private · Planning Engineer')).toBeTruthy();
});

test('government approval starts with the Team Engineer and advances to the Government Contractor', () => {
  render(<App />);
  switchAccount('deputy-engineer@demo.local');
  open('Reviews');
  expect(screen.queryByRole('button', { name: 'Approve' })).toBeNull();
  switchAccount('team-engineer@demo.local');
  open('Reviews');
  open('Approve');
  expect(screen.getByText('Government Contractor', { selector: 'small' })).toBeTruthy();
  switchAccount('government-contractor@demo.local');
  open('Reviews');
  open('Approve');
  expect(screen.getByText('Junior Engineer', { selector: 'small' })).toBeTruthy();
});
