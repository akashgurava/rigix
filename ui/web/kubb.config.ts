import { adapterOas } from '@kubb/adapter-oas';
import { pluginTs } from '@kubb/plugin-ts';
import { pluginZod } from '@kubb/plugin-zod';

export default {
  input: '../../docs/specs/openapi.json',
  output: {
    path: './src/api/generated',
    clean: true,
  },
  adapter: adapterOas({ validate: true }),
  plugins: [
    pluginTs({
      output: {
        path: './types',
      },
    }),
    pluginZod({
      output: {
        path: './zod',
      },
      typed: true,
      unknownType: 'unknown',
    }),
  ],
};
