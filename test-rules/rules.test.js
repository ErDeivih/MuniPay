// Tests de reglas de seguridad de MuniPay (Firestore + Storage) con el emulador de Firebase.
// Ejecutar con: npm test   (dentro de test-rules/, levanta el emulador solo)
import { after, before, beforeEach, describe, it } from 'node:test';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  addDoc,
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  limit,
  orderBy,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';
import { deleteObject, getBytes, ref, uploadBytes } from 'firebase/storage';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const PROJECT_ID = 'demo-munipay';
const OLD = new Date('2020-01-01T00:00:00Z');

let env;

// Usuarios ficticios
//   Equipo A: adminA (admin), playerA (jugador)
//   Equipo B: adminB (admin)
//   outsider: sin equipo
const ctx = (uid) => env.authenticatedContext(uid, { email: `${uid}@example.test` });
const fsOf = (uid) => ctx(uid).firestore();
const stOf = (uid) => ctx(uid).storage();

const member = (teamId, userId, rol) => ({
  teamId,
  userId,
  rol,
  estado: 'activo',
  joinedAt: OLD,
  userName: userId,
  userEmail: `${userId}@example.test`,
  userPhotoURL: null,
});

async function seed() {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (c) => {
    const db = c.firestore();
    await setDoc(doc(db, 'users/adminA'), { nombre: 'Ana', apellido: 'A', email: 'adminA@example.test' });
    await setDoc(doc(db, 'users/adminB'), { nombre: 'Bea', apellido: 'B', email: 'adminB@example.test' });
    await setDoc(doc(db, 'users/outsider'), { nombre: 'Out', apellido: 'Sider', email: 'outsider@example.test' });

    await setDoc(doc(db, 'teams/tA'), {
      nombre: 'Equipo A', creadoPor: 'adminA', createdAt: OLD,
      invitationCode: 'AAAA1111', invitationActive: true,
    });
    await setDoc(doc(db, 'teams/tB'), {
      nombre: 'Equipo B', creadoPor: 'adminB', createdAt: OLD,
      invitationCode: 'BBBB2222', invitationActive: true,
    });
    await setDoc(doc(db, 'teams/tClosed'), {
      nombre: 'Cerrado', creadoPor: 'adminA', createdAt: OLD,
      invitationCode: 'CLOSED11', invitationActive: true, acceptingMembers: false,
    });
    await setDoc(doc(db, 'invites/AAAA1111'), { teamId: 'tA' });
    await setDoc(doc(db, 'invites/BBBB2222'), { teamId: 'tB' });
    await setDoc(doc(db, 'invites/CLOSED11'), { teamId: 'tClosed' });

    await setDoc(doc(db, 'teamMembers/tA_adminA'), member('tA', 'adminA', 'admin'));
    await setDoc(doc(db, 'teamMembers/tA_playerA'), member('tA', 'playerA', 'jugador'));
    await setDoc(doc(db, 'teamMembers/tB_adminB'), member('tB', 'adminB', 'admin'));
    await setDoc(doc(db, 'teamMembers/tClosed_adminA'), member('tClosed', 'adminA', 'admin'));

    await setDoc(doc(db, 'fines/fA1'), {
      teamId: 'tA', jugadorId: 'playerA', jugadorName: 'playerA', monto: 5, montoPagado: 0,
      montoPendiente: 5, estado: 'pendiente', createdAt: OLD,
    });
    await setDoc(doc(db, 'fines/fA2'), {
      teamId: 'tA', jugadorId: 'adminA', jugadorName: 'adminA', monto: 3, montoPagado: 0,
      montoPendiente: 3, estado: 'pendiente', createdAt: OLD,
    });
    await setDoc(doc(db, 'payments/pA1'), {
      teamId: 'tA', fineId: 'fA1', jugadorId: 'playerA', jugadorName: 'playerA',
      montoPagado: 2, fechaPago: OLD,
    });
    await setDoc(doc(db, 'payments/pB1'), {
      teamId: 'tB', fineId: 'fB1', jugadorId: 'adminB', jugadorName: 'adminB',
      montoPagado: 9, fechaPago: OLD,
    });
    await setDoc(doc(db, 'expenses/eA1'), { teamId: 'tA', monto: 10, concepto: 'Balones', fecha: OLD });
    await setDoc(doc(db, 'expenses/eB1'), { teamId: 'tB', monto: 20, concepto: 'Cena', fecha: OLD });
    await setDoc(doc(db, 'sanctions/sA1'), { teamId: 'tA', nombre: 'Tarde', monto: 1 });
    await setDoc(doc(db, 'tempPlayers/tpA1'), { teamId: 'tA', nombre: 'Temp', apellido: 'Uno', createdAt: OLD });
  });
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: readFileSync(resolve(root, 'firestore.rules'), 'utf8') },
    storage: { rules: readFileSync(resolve(root, 'storage.rules'), 'utf8') },
  });
});

after(async () => {
  await env?.cleanup();
});

describe('Firestore', () => {
  beforeEach(seed);

  describe('pagos, multas y gastos: aislamiento entre equipos', () => {
    it('un miembro del equipo A lee los pagos de A', async () => {
      await assertSucceeds(getDoc(doc(fsOf('playerA'), 'payments/pA1')));
      await assertSucceeds(getDocs(query(collection(fsOf('playerA'), 'payments'), where('teamId', '==', 'tA'), orderBy('fechaPago', 'desc'))));
    });

    it('el admin del equipo B NO lee los pagos del equipo A (documento ni consulta)', async () => {
      await assertFails(getDoc(doc(fsOf('adminB'), 'payments/pA1')));
      await assertFails(getDocs(query(collection(fsOf('adminB'), 'payments'), where('teamId', '==', 'tA'))));
    });

    it('un usuario sin equipo no puede listar pagos, multas ni gastos', async () => {
      await assertFails(getDocs(collection(fsOf('outsider'), 'payments')));
      await assertFails(getDocs(query(collection(fsOf('outsider'), 'payments'), where('teamId', '==', 'tA'))));
      await assertFails(getDocs(query(collection(fsOf('outsider'), 'fines'), where('teamId', '==', 'tA'))));
      await assertFails(getDocs(collection(fsOf('outsider'), 'payments')));
    });

    it('un usuario anonimo/sin sesion no lee nada', async () => {
      const anon = env.unauthenticatedContext().firestore();
      await assertFails(getDoc(doc(anon, 'payments/pA1')));
      await assertFails(getDoc(doc(anon, 'users/adminA')));
    });

    it('gastos: la consulta con limit() ya no es un atajo para leer gastos ajenos', async () => {
      await assertFails(getDocs(query(collection(fsOf('adminB'), 'expenses'), where('teamId', '==', 'tA'), limit(5))));
      await assertFails(getDocs(query(collection(fsOf('outsider'), 'expenses'), limit(1))));
      await assertSucceeds(getDocs(query(collection(fsOf('playerA'), 'expenses'), where('teamId', '==', 'tA'), orderBy('fecha', 'desc'))));
    });

    it('un admin de otro equipo no puede escribir en el equipo A', async () => {
      const db = fsOf('adminB');
      await assertFails(addDoc(collection(db, 'payments'), { teamId: 'tA', fineId: 'fA1', jugadorId: 'playerA', montoPagado: 1 }));
      await assertFails(addDoc(collection(db, 'fines'), { teamId: 'tA', jugadorId: 'playerA', monto: 1 }));
      await assertFails(updateDoc(doc(db, 'fines/fA1'), { monto: 0 }));
      await assertFails(deleteDoc(doc(db, 'expenses/eA1')));
      await assertFails(deleteDoc(doc(db, 'teams/tA')));
    });

    it('un jugador (no admin) no crea, edita ni borra multas, pagos ni gastos', async () => {
      const db = fsOf('playerA');
      await assertFails(addDoc(collection(db, 'fines'), { teamId: 'tA', jugadorId: 'playerA', monto: 1 }));
      await assertFails(addDoc(collection(db, 'payments'), { teamId: 'tA', fineId: 'fA1', jugadorId: 'playerA', montoPagado: 5 }));
      await assertFails(updateDoc(doc(db, 'fines/fA1'), { monto: 0, montoPendiente: 0, estado: 'pagada' }));
      await assertFails(deleteDoc(doc(db, 'payments/pA1')));
      await assertFails(addDoc(collection(db, 'expenses'), { teamId: 'tA', monto: 1, concepto: 'x' }));
      await assertFails(deleteDoc(doc(db, 'sanctions/sA1')));
    });

    it('el admin de A gestiona multas, pagos y gastos de A (flujo normal de la app)', async () => {
      const db = fsOf('adminA');
      await assertSucceeds(addDoc(collection(db, 'fines'), { teamId: 'tA', jugadorId: 'playerA', monto: 4, createdAt: serverTimestamp() }));
      await assertSucceeds(addDoc(collection(db, 'payments'), { teamId: 'tA', fineId: 'fA1', jugadorId: 'playerA', montoPagado: 1, fechaPago: serverTimestamp() }));
      await assertSucceeds(updateDoc(doc(db, 'fines/fA1'), { montoPagado: 1, montoPendiente: 4, estado: 'parcial' }));
      await assertSucceeds(addDoc(collection(db, 'expenses'), { teamId: 'tA', monto: 7, concepto: 'x', fecha: serverTimestamp() }));
      await assertSucceeds(deleteDoc(doc(db, 'payments/pA1')));
      // No puede mover un documento a otro equipo
      await assertFails(updateDoc(doc(db, 'fines/fA1'), { teamId: 'tB' }));
    });
  });

  describe('usuarios y equipos', () => {
    it('cada usuario lee su perfil pero no el de otros', async () => {
      await assertSucceeds(getDoc(doc(fsOf('adminA'), 'users/adminA')));
      await assertFails(getDoc(doc(fsOf('adminB'), 'users/adminA')));
      await assertFails(getDoc(doc(fsOf('playerA'), 'users/adminA')));
      await assertFails(getDocs(collection(fsOf('outsider'), 'users')));
    });

    it('cada usuario escribe solo su propio perfil', async () => {
      await assertSucceeds(setDoc(doc(fsOf('outsider'), 'users/outsider'), { nombre: 'Nuevo' }, { merge: true }));
      await assertFails(setDoc(doc(fsOf('outsider'), 'users/adminA'), { nombre: 'Hack' }, { merge: true }));
    });

    it('no se pueden listar ni buscar equipos (ni siquiera por codigo)', async () => {
      const db = fsOf('outsider');
      await assertFails(getDocs(collection(db, 'teams')));
      await assertFails(getDocs(query(collection(db, 'teams'), limit(10))));
      await assertFails(getDocs(query(collection(db, 'teams'), where('invitationCode', '==', 'AAAA1111'), where('invitationActive', '==', true), limit(1))));
    });

    it('un no miembro no lee el documento del equipo; un miembro si', async () => {
      await assertFails(getDoc(doc(fsOf('outsider'), 'teams/tA')));
      await assertFails(getDoc(doc(fsOf('adminB'), 'teams/tA')));
      await assertSucceeds(getDoc(doc(fsOf('playerA'), 'teams/tA')));
    });

    it('un miembro no puede borrar el equipo ni cambiarlo; el admin si', async () => {
      await assertFails(deleteDoc(doc(fsOf('playerA'), 'teams/tA')));
      await assertFails(updateDoc(doc(fsOf('playerA'), 'teams/tA'), { nombre: 'Mio' }));
      await assertSucceeds(updateDoc(doc(fsOf('adminA'), 'teams/tA'), { acceptingMembers: false }));
      await assertFails(updateDoc(doc(fsOf('adminA'), 'teams/tA'), { creadoPor: 'adminB' }));
      await assertSucceeds(deleteDoc(doc(fsOf('adminA'), 'teams/tA')));
    });

    it('el admin borra el equipo entero en un lote (miembros + datos + equipo), como _deleteTeamCompletely', async () => {
      const db = fsOf('adminA');
      const batch = writeBatch(db);
      batch.delete(doc(db, 'teamMembers/tA_playerA'));
      batch.delete(doc(db, 'teamMembers/tA_adminA'));
      batch.delete(doc(db, 'fines/fA1'));
      batch.delete(doc(db, 'payments/pA1'));
      batch.delete(doc(db, 'expenses/eA1'));
      batch.delete(doc(db, 'teams/tA'));
      await assertSucceeds(batch.commit());
    });
  });

  describe('roles: nadie se hace admin', () => {
    it('un jugador no puede auto-promocionarse a admin editando su membresia', async () => {
      await assertFails(updateDoc(doc(fsOf('playerA'), 'teamMembers/tA_playerA'), { rol: 'admin' }));
    });

    it('un jugador no puede cambiar su estado ni su equipo', async () => {
      await assertFails(updateDoc(doc(fsOf('playerA'), 'teamMembers/tA_playerA'), { estado: 'inactivo' }));
      await assertFails(updateDoc(doc(fsOf('playerA'), 'teamMembers/tA_playerA'), { teamId: 'tB' }));
    });

    it('un usuario de fuera no puede crearse una membresia de admin en un equipo ajeno', async () => {
      const db = fsOf('outsider');
      await assertFails(setDoc(doc(db, 'teamMembers/tA_outsider'), { ...member('tA', 'outsider', 'admin'), joinedAt: serverTimestamp() }));
    });

    it('el creador original tampoco puede volver a ser admin pasado el momento de crear el equipo', async () => {
      // adminA fue expulsado (se borra su membresia) y las 5 minutos de la creacion ya pasaron (equipo de 2020)
      await env.withSecurityRulesDisabled((c) => deleteDoc(doc(c.firestore(), 'teamMembers/tA_adminA')));
      await assertFails(setDoc(doc(fsOf('adminA'), 'teamMembers/tA_adminA'), { ...member('tA', 'adminA', 'admin'), joinedAt: serverTimestamp() }));
    });

    it('no se puede crear la membresia de otro usuario', async () => {
      const db = fsOf('outsider');
      await assertFails(setDoc(doc(db, 'teamMembers/tA_someoneElse'), { ...member('tA', 'someoneElse', 'jugador'), inviteCode: 'AAAA1111', joinedAt: serverTimestamp() }));
    });

    it('un admin promueve y degrada a otros miembros de su equipo (flujo de la app)', async () => {
      const db = fsOf('adminA');
      await assertSucceeds(updateDoc(doc(db, 'teamMembers/tA_playerA'), { rol: 'admin' }));
      await assertSucceeds(updateDoc(doc(db, 'teamMembers/tA_playerA'), { rol: 'jugador' }));
      // pero no a miembros de otro equipo, ni con roles inventados
      await assertFails(updateDoc(doc(db, 'teamMembers/tB_adminB'), { rol: 'jugador' }));
      await assertFails(updateDoc(doc(db, 'teamMembers/tA_playerA'), { rol: 'superadmin' }));
    });

    it('un miembro actualiza su nombre/foto (updateUserNameInAllTeams) pero no su rol', async () => {
      const db = fsOf('playerA');
      await assertSucceeds(updateDoc(doc(db, 'teamMembers/tA_playerA'), { userName: 'Nuevo Nombre' }));
      await assertFails(updateDoc(doc(db, 'teamMembers/tA_playerA'), { userName: 'Nuevo', rol: 'admin' }));
    });

    it('un jugador no puede expulsar a otros; un admin si; cada uno puede salirse', async () => {
      await assertFails(deleteDoc(doc(fsOf('playerA'), 'teamMembers/tA_adminA')));
      await assertSucceeds(deleteDoc(doc(fsOf('playerA'), 'teamMembers/tA_playerA')));
      await assertSucceeds(deleteDoc(doc(fsOf('adminA'), 'teamMembers/tA_adminA')));
    });
  });

  describe('crear equipo y unirse', () => {
    it('crear equipo: el creador queda como admin y publica su codigo (createTeam)', async () => {
      const db = fsOf('outsider');
      const teamRef = await assertSucceeds(addDoc(collection(db, 'teams'), {
        nombre: 'Nuevo', creadoPor: 'outsider', createdAt: serverTimestamp(),
        invitationCode: 'NEWCODE1', invitationActive: true,
      }));
      await assertSucceeds(setDoc(doc(db, `teamMembers/${teamRef.id}_outsider`), {
        teamId: teamRef.id, userId: 'outsider', rol: 'admin', estado: 'activo',
        joinedAt: serverTimestamp(), userName: 'Out', userEmail: 'outsider@example.test', userPhotoURL: null,
      }));
      await assertSucceeds(setDoc(doc(db, 'invites/NEWCODE1'), { teamId: teamRef.id }));
      await assertSucceeds(getDoc(doc(db, `teams/${teamRef.id}`)));
    });

    it('crear equipo a nombre de otro usuario o con fecha falsa se rechaza', async () => {
      const db = fsOf('outsider');
      await assertFails(addDoc(collection(db, 'teams'), { nombre: 'X', creadoPor: 'adminA', createdAt: serverTimestamp() }));
      await assertFails(addDoc(collection(db, 'teams'), { nombre: 'X', creadoPor: 'outsider', createdAt: OLD }));
    });

    it('no se puede registrar un codigo de invitacion falso para un equipo ajeno', async () => {
      await assertFails(setDoc(doc(fsOf('outsider'), 'invites/HACK1234'), { teamId: 'tA' }));
      await assertFails(setDoc(doc(fsOf('adminB'), 'invites/HACK1234'), { teamId: 'tA' }));
      // un admin de A tampoco puede inventar un codigo que no esta en el documento del equipo
      await assertFails(setDoc(doc(fsOf('adminA'), 'invites/OTHER999'), { teamId: 'tA' }));
    });

    it('unirse con un codigo valido entra como jugador (joinTeam)', async () => {
      const db = fsOf('outsider');
      const invite = await assertSucceeds(getDoc(doc(db, 'invites/AAAA1111')));
      const teamId = invite.data().teamId;
      await assertSucceeds(getDocs(query(collection(db, 'teamMembers'), where('teamId', '==', teamId), where('userId', '==', 'outsider'), limit(1))));
      await assertSucceeds(setDoc(doc(db, `teamMembers/${teamId}_outsider`), {
        teamId, userId: 'outsider', rol: 'jugador', estado: 'activo', joinedAt: serverTimestamp(),
        userName: 'Out', userEmail: 'outsider@example.test', userPhotoURL: null, inviteCode: 'AAAA1111',
      }));
      await assertSucceeds(getDoc(doc(db, 'teams/tA')));
      await assertSucceeds(getDocs(query(collection(db, 'teamMembers'), where('teamId', '==', 'tA'), where('estado', '==', 'activo'))));
    });

    it('unirse con codigo valido pero pidiendo rol admin se rechaza', async () => {
      await assertFails(setDoc(doc(fsOf('outsider'), 'teamMembers/tA_outsider'), {
        teamId: 'tA', userId: 'outsider', rol: 'admin', estado: 'activo', joinedAt: serverTimestamp(),
        userName: 'Out', userEmail: 'o@e.test', inviteCode: 'AAAA1111',
      }));
    });

    it('unirse sin codigo, con un codigo de otro equipo o inexistente se rechaza', async () => {
      const db = fsOf('outsider');
      const base = { teamId: 'tA', userId: 'outsider', rol: 'jugador', estado: 'activo', userName: 'Out', userEmail: 'o@e.test' };
      await assertFails(setDoc(doc(db, 'teamMembers/tA_outsider'), { ...base, joinedAt: serverTimestamp() }));
      await assertFails(setDoc(doc(db, 'teamMembers/tA_outsider'), { ...base, joinedAt: serverTimestamp(), inviteCode: 'BBBB2222' }));
      await assertFails(setDoc(doc(db, 'teamMembers/tA_outsider'), { ...base, joinedAt: serverTimestamp(), inviteCode: 'NOEXISTE' }));
    });

    it('un equipo cerrado a nuevos miembros no admite uniones', async () => {
      await assertFails(setDoc(doc(fsOf('outsider'), 'teamMembers/tClosed_outsider'), {
        teamId: 'tClosed', userId: 'outsider', rol: 'jugador', estado: 'activo', joinedAt: serverTimestamp(),
        userName: 'Out', userEmail: 'o@e.test', inviteCode: 'CLOSED11',
      }));
    });

    it('los codigos no se pueden listar', async () => {
      await assertFails(getDocs(collection(fsOf('outsider'), 'invites')));
      await assertFails(getDocs(collection(fsOf('adminA'), 'invites')));
    });

    it('regenerar codigo (lote: equipo + invite nuevo + invite viejo) lo puede hacer el admin, no un jugador', async () => {
      const db = fsOf('adminA');
      const batch = writeBatch(db);
      batch.update(doc(db, 'teams/tA'), { invitationCode: 'ROTATED1', invitationActive: true });
      batch.set(doc(db, 'invites/ROTATED1'), { teamId: 'tA' });
      batch.delete(doc(db, 'invites/AAAA1111'));
      await assertSucceeds(batch.commit());

      const pdb = fsOf('playerA');
      const pbatch = writeBatch(pdb);
      pbatch.update(doc(pdb, 'teams/tA'), { invitationCode: 'STOLEN11' });
      pbatch.set(doc(pdb, 'invites/STOLEN11'), { teamId: 'tA' });
      await assertFails(pbatch.commit());
    });
  });

  describe('lecturas que hace la app (no se rompe nada)', () => {
    it('getUserTeams: membresias propias + documento del equipo', async () => {
      const db = fsOf('playerA');
      await assertSucceeds(getDocs(query(collection(db, 'teamMembers'), where('userId', '==', 'playerA'), where('estado', '==', 'activo'))));
      await assertSucceeds(getDoc(doc(db, 'teams/tA')));
    });

    it('getUserRole: leer la propia membresia, exista o no', async () => {
      await assertSucceeds(getDoc(doc(fsOf('playerA'), 'teamMembers/tA_playerA')));
      await assertSucceeds(getDoc(doc(fsOf('outsider'), 'teamMembers/tA_outsider'))); // no existe, pero es la suya
      await assertFails(getDoc(doc(fsOf('outsider'), 'teamMembers/tA_adminA')));
    });

    it('un jugador lee miembros, multas, pagos, sanciones y jugadores temporales de su equipo', async () => {
      const db = fsOf('playerA');
      await assertSucceeds(getDocs(query(collection(db, 'teamMembers'), where('teamId', '==', 'tA'), where('estado', '==', 'activo'))));
      await assertSucceeds(getDocs(query(collection(db, 'fines'), where('teamId', '==', 'tA'), orderBy('createdAt', 'desc'))));
      await assertSucceeds(getDocs(query(collection(db, 'payments'), where('fineId', '==', 'fA1'), where('teamId', '==', 'tA'))));
      await assertSucceeds(getDocs(query(collection(db, 'sanctions'), where('teamId', '==', 'tA'), orderBy('nombre'))));
      await assertSucceeds(getDocs(query(collection(db, 'tempPlayers'), where('teamId', '==', 'tA'))));
    });

    it('un usuario de otro equipo no lee miembros, sanciones ni jugadores temporales de A', async () => {
      const db = fsOf('adminB');
      await assertFails(getDocs(query(collection(db, 'teamMembers'), where('teamId', '==', 'tA'))));
      await assertFails(getDocs(query(collection(db, 'sanctions'), where('teamId', '==', 'tA'))));
      await assertFails(getDocs(query(collection(db, 'tempPlayers'), where('teamId', '==', 'tA'))));
    });
  });

  describe('abandonar el equipo (leaveTeam)', () => {
    it('el jugador crea su jugador temporal y desvincula SUS multas y pagos', async () => {
      const db = fsOf('playerA');
      const tp = await assertSucceeds(addDoc(collection(db, 'tempPlayers'), {
        teamId: 'tA', nombre: 'player', apellido: 'A', originalUserId: 'playerA', createdAt: serverTimestamp(), createdBy: 'playerA',
      }));
      await assertSucceeds(updateDoc(doc(db, 'fines/fA1'), { tempPlayerId: tp.id, jugadorName: 'playerA', jugadorId: deleteField() }));
      await assertSucceeds(updateDoc(doc(db, 'payments/pA1'), { tempPlayerId: tp.id, jugadorName: 'playerA', jugadorId: deleteField() }));
      await assertSucceeds(deleteDoc(doc(db, 'teamMembers/tA_playerA')));
    });

    it('el jugador NO puede usar esa via para tocar multas de otros ni cambiar importes', async () => {
      const db = fsOf('playerA');
      await assertFails(updateDoc(doc(db, 'fines/fA2'), { tempPlayerId: 'x', jugadorName: 'adminA', jugadorId: deleteField() }));
      await assertFails(updateDoc(doc(db, 'fines/fA1'), { tempPlayerId: 'x', jugadorId: deleteField(), monto: 0 }));
      await assertFails(updateDoc(doc(db, 'fines/fA1'), { jugadorName: 'otro' })); // sin quitar jugadorId
    });

    it('el jugador no crea jugadores temporales a nombre de otro', async () => {
      await assertFails(addDoc(collection(fsOf('playerA'), 'tempPlayers'), { teamId: 'tA', nombre: 'X', apellido: 'Y', originalUserId: 'adminA' }));
      await assertFails(addDoc(collection(fsOf('adminB'), 'tempPlayers'), { teamId: 'tA', nombre: 'X', apellido: 'Y', originalUserId: 'adminB' }));
    });
  });
});

describe('Storage', () => {
  const jpeg = (bytes = 1024) => new Uint8Array(bytes).fill(0xff);
  const meta = { contentType: 'image/jpeg' };
  const path = 'team-photos/tA_photo.jpg';

  beforeEach(async () => {
    await seed();
    await env.clearStorage();
    // foto ya subida por el admin de A (sin reglas)
    await env.withSecurityRulesDisabled(async (c) => {
      await uploadBytes(ref(c.storage(), path), jpeg(), meta);
    });
  });

  it('el admin del equipo sube y borra la foto de su equipo', async () => {
    await assertSucceeds(uploadBytes(ref(stOf('adminA'), path), jpeg(), meta));
    await assertSucceeds(deleteObject(ref(stOf('adminA'), path)));
  });

  it('un jugador no admin no puede subir ni borrar la foto', async () => {
    await assertFails(uploadBytes(ref(stOf('playerA'), path), jpeg(), meta));
    await assertFails(deleteObject(ref(stOf('playerA'), path)));
  });

  it('el admin de otro equipo no puede tocar la foto del equipo A', async () => {
    await assertFails(uploadBytes(ref(stOf('adminB'), path), jpeg(), meta));
    await assertFails(deleteObject(ref(stOf('adminB'), path)));
  });

  it('solo los miembros del equipo leen la foto (no es publica)', async () => {
    await assertSucceeds(getBytes(ref(stOf('playerA'), path)));
    await assertSucceeds(getBytes(ref(stOf('adminA'), path)));
    await assertFails(getBytes(ref(stOf('adminB'), path)));
    await assertFails(getBytes(ref(stOf('outsider'), path)));
    await assertFails(getBytes(ref(env.unauthenticatedContext().storage(), path)));
  });

  it('sin sesion no se puede escribir', async () => {
    await assertFails(uploadBytes(ref(env.unauthenticatedContext().storage(), path), jpeg(), meta));
  });

  it('solo JPEG y menos de 2 MB', async () => {
    await assertFails(uploadBytes(ref(stOf('adminA'), path), jpeg(), { contentType: 'text/html' }));
    await assertFails(uploadBytes(ref(stOf('adminA'), path), jpeg(), { contentType: 'application/pdf' }));
    await assertFails(uploadBytes(ref(stOf('adminA'), path), jpeg(2 * 1024 * 1024 + 1), meta));
    await assertSucceeds(uploadBytes(ref(stOf('adminA'), path), jpeg(1024 * 1024), meta));
  });

  it('cualquier otra ruta o nombre queda denegado', async () => {
    await assertFails(uploadBytes(ref(stOf('adminA'), 'cualquier/cosa.jpg'), jpeg(), meta));
    await assertFails(uploadBytes(ref(stOf('adminA'), 'team-photos/tA_otro.jpg'), jpeg(), meta));
    await assertFails(uploadBytes(ref(stOf('adminA'), 'team-photos/sub/tA_photo.jpg'), jpeg(), meta));
    await assertFails(getBytes(ref(stOf('adminA'), 'cualquier/cosa.jpg')));
  });
});
